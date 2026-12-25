//! Fan curve for the Topton F12 (Chipsea CSCE2010 EC, firmware of Jun 10 2025).
//!
//! The EC firmware caps its own fan table at 2300 RPM. Table index 38 reads past the
//! table and yields a target the fan can never reach, so the EC raises the fan power by
//! 1% every 0.5 s. Rewriting the power faster than that holds any level we want.
//! If this daemon dies, the EC keeps raising it and the fan ends up at full speed.
//! Index 14 is the last real entry; writing it returns the fan to the EC's own table.

mod curve;
pub use curve::{CURVE, Curve};

const SIO: u16 = 0x2e;
pub const BASE: u16 = 0x690;
const CHIP_ID: u16 = 0x2010;
const DWORD_MODE: u8 = 2;

const POWER: u32 = 0x2000_0F78;
const INDEX: u32 = 0x2000_0F7C;
const STATE: u32 = 0x2000_0F88;
const TEMP: u32 = 0x2000_5098;
const RPM: u32 = 0x2000_50F0;

const HOLD: u8 = 38;
const NORMAL: u8 = 14;
const RUNNING: u8 = 2;

/// Must stay below the EC's own 0.5 s step, or the fan power drifts upwards.
const TICK_US: u32 = 400_000;
/// Speeding up: 2% per tick, about 5% per second.
const UP_STEP: u8 = 2;
/// Slowing down: after about 5 s of lower demand, 1% every 2 ticks.
const DOWN_DELAY_TICKS: u32 = 12;
const DOWN_TICKS: u32 = 2;

/// FNV-1a of the EC code and data this relies on: fan task, power setter, fan table.
const FIRMWARE: [(u32, u32, u64); 3] = [
    (0x08002fc0, 0x080031a0, 0xe0d443952053aa23),
    (0x080085a8, 0x08008610, 0xb8e508f933e8b3c8),
    (0x08011680, 0x0801176c, 0x4786e16f591a8276),
];

pub trait Io {
    fn inb(&mut self, port: u16) -> u8;
    fn outb(&mut self, port: u16, value: u8);
    fn outl(&mut self, port: u16, value: u32);
    fn nap(&mut self, us: u32);
    fn stopping(&self) -> bool;
    fn report(&mut self, status: Status);
}

#[derive(Clone, Copy, Debug)]
pub struct Status {
    pub temp: u8,
    pub want: u8,
    pub power: u8,
    pub rpm: u16,
}

#[derive(Debug, PartialEq)]
pub enum Error {
    /// Worth trying again, e.g. the controller was reset.
    Retry(String),
    /// Not the controller or firmware this was written for.
    Unsupported(String),
}

/// The only values that are ever written to the controller's memory.
#[derive(Clone, Copy)]
enum Write {
    Hold,
    Normal,
    Power(u8),
}

struct Ec<'a, I: Io>(&'a mut I);

impl<I: Io> Ec<'_, I> {
    fn cfg(&mut self, reg: u8) -> u8 {
        self.0.outb(SIO, reg);
        self.0.inb(SIO + 1)
    }

    fn cfg16(&mut self, reg: u8) -> u16 {
        u16::from_be_bytes([self.cfg(reg), self.cfg(reg + 1)])
    }

    fn read(&mut self, addr: u32) -> [u8; 4] {
        for (i, byte) in addr.to_le_bytes().into_iter().enumerate().rev() {
            self.0.outb(BASE + 4 + i as u16, byte);
        }
        self.0.nap(500);
        std::array::from_fn(|i| self.0.inb(BASE + 8 + i as u16))
    }

    /// Same port sequence the BIOS uses. Returns the value read back.
    fn write(&mut self, what: Write) -> u8 {
        let (addr, value) = match what {
            Write::Hold => (INDEX, HOLD),
            Write::Normal => (INDEX, NORMAL),
            Write::Power(p) => (POWER, p.clamp(29, 99)),
        };
        self.0.outl(BASE + 4, addr);
        self.0.nap(10_000);
        self.0.outl(BASE + 8, value.into());
        self.0.nap(10_000);
        self.read(addr)[0]
    }

    fn verify(&mut self) -> Result<(), Error> {
        for key in [0xA5, 0x69, 0x87] {
            self.0.outb(SIO, key);
            self.0.nap(1000);
        }
        let id = self.cfg16(0x20);
        let mut window = None;
        if id == CHIP_ID {
            self.0.outb(SIO, 0x07);
            self.0.outb(SIO + 1, 0x0A);
            self.0.nap(1000);
            window = (self.cfg(0x30) & 1 == 1).then(|| self.cfg16(0x60));
        }
        for key in [0x87, 0x69, 0xA5] {
            self.0.outb(SIO, key);
        }
        if window != Some(BASE) || self.0.inb(BASE + 1) != DWORD_MODE {
            return Err(Error::Unsupported(format!("unexpected controller (id {id:#06x})")));
        }
        for (from, to, expected) in FIRMWARE {
            let mut hash = 0xcbf2_9ce4_8422_2325_u64;
            for addr in (from..to).step_by(4) {
                for byte in self.read(addr) {
                    hash = (hash ^ u64::from(byte)).wrapping_mul(0x100_0000_01b3);
                }
            }
            if hash != expected {
                return Err(Error::Unsupported(format!(
                    "controller firmware differs at {from:#010x}, not touching the fan"
                )));
            }
        }
        Ok(())
    }

    fn release(&mut self) -> Result<(), Error> {
        if self.read(INDEX)[0] <= NORMAL {
            return Ok(());
        }
        for _ in 0..5 {
            if self.write(Write::Normal) <= NORMAL {
                eprintln!("fan returned to the controller's own table");
                return Ok(());
            }
            self.0.nap(100_000);
        }
        Err(Error::Retry("could not return the fan to the controller's own table".into()))
    }

    fn control(&mut self, curve: &Curve, mut power: u8) -> Result<(), Error> {
        let (mut cooler, mut missed, mut stalled) = (0_u32, 0, 0);
        for tick in 0_u64.. {
            if self.0.stopping() {
                break;
            }
            let temp = self.read(TEMP)[0];
            let want = curve.power(temp);
            if want >= power {
                cooler = 0;
                power = want.min(power + UP_STEP);
            } else {
                cooler += 1;
                if cooler > DOWN_DELAY_TICKS && cooler.is_multiple_of(DOWN_TICKS) {
                    power -= 1;
                }
            }

            let index = self.read(INDEX)[0];
            if index != HOLD || self.read(STATE)[0] != RUNNING {
                return Err(Error::Retry(format!("controller changed state by itself (index {index})")));
            }
            // The EC adds 1 before applying the power, so write one less.
            let now = self.read(POWER)[0];
            if now != power - 1 && !(power == 100 && now >= 99) {
                let got = self.write(Write::Power(power - 1));
                missed = if got == power - 1 || got == power { 0 } else { missed + 1 };
                if missed >= 5 {
                    return Err(Error::Retry(format!(
                        "controller ignores the fan power (wrote {}, read {got})",
                        power - 1
                    )));
                }
            }

            if tick.is_multiple_of(5) {
                let [_, _, lo, hi] = self.read(RPM);
                let rpm = u16::from_le_bytes([lo, hi]);
                self.0.report(Status { temp, want, power, rpm });
                stalled = if rpm < 500 { stalled + 1 } else { 0 };
                if stalled == 10 {
                    eprintln!("WARNING: fan is at {rpm} RPM, check it");
                }
            }
            self.0.nap(TICK_US);
        }
        Ok(())
    }
}

pub fn run(io: &mut impl Io, curve: &Curve) -> Result<(), Error> {
    let mut ec = Ec(io);
    ec.verify()?;

    let mut waited = 0;
    while ec.read(STATE)[0] != RUNNING {
        if ec.0.stopping() {
            return Ok(());
        }
        waited += 1;
        if waited > 60 {
            return Err(Error::Retry("fan did not start normally".into()));
        }
        ec.0.nap(1_000_000);
    }

    let [power, power_rest @ ..] = ec.read(POWER);
    let [index, index_rest @ ..] = ec.read(INDEX);
    if power_rest != [0; 3] || index_rest != [0; 3] || power > 100 || (index > NORMAL && index != HOLD) {
        return Err(Error::Unsupported("fan variables look wrong, not touching the fan".into()));
    }
    if ec.0.stopping() {
        return Ok(());
    }

    let result = if ec.write(Write::Hold) == HOLD {
        eprintln!("controlling the fan");
        ec.control(curve, power)
    } else {
        Err(Error::Retry("controller did not accept the change".into()))
    };
    let released = ec.release();
    result.and(released)
}
