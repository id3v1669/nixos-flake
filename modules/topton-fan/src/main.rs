use std::arch::asm;
use std::fs::{self, File};
use std::path::PathBuf;
use std::process::ExitCode;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;
use std::{env, io, mem, ptr, thread};

use topton_fan::{BASE, CURVE, Error, Io, Status, run};

const LOCK: &str = "/run/topton-fan.lock";
const RETRY: u8 = 1;
const UNSUPPORTED: u8 = 3;

static STOP: AtomicBool = AtomicBool::new(false);

extern "C" fn on_signal(_: libc::c_int) {
    STOP.store(true, Ordering::Relaxed);
}

struct Ports {
    status_file: Option<PathBuf>,
    verbose: bool,
}

impl Ports {
    fn open(verbose: bool) -> io::Result<Self> {
        for (from, count) in [(0x2e, 2), (BASE.into(), 16)] {
            // SAFETY: only grants this process access to the controller's own ports.
            if unsafe { libc::ioperm(from, count, 1) } != 0 {
                return Err(io::Error::last_os_error());
            }
        }
        let status_file = env::var_os("RUNTIME_DIRECTORY").map(|d| PathBuf::from(d).join("status"));
        Ok(Self { status_file, verbose })
    }
}

// SAFETY (all port instructions): lib.rs only uses the ports granted in Ports::open.
impl Io for Ports {
    fn inb(&mut self, port: u16) -> u8 {
        let value;
        unsafe { asm!("in al, dx", in("dx") port, out("al") value, options(nomem, nostack, preserves_flags)) };
        value
    }

    fn outb(&mut self, port: u16, value: u8) {
        unsafe { asm!("out dx, al", in("dx") port, in("al") value, options(nomem, nostack, preserves_flags)) };
    }

    fn outl(&mut self, port: u16, value: u32) {
        unsafe { asm!("out dx, eax", in("dx") port, in("eax") value, options(nomem, nostack, preserves_flags)) };
    }

    fn nap(&mut self, us: u32) {
        thread::sleep(Duration::from_micros(us.into()));
    }

    fn stopping(&self) -> bool {
        STOP.load(Ordering::Relaxed)
    }

    fn report(&mut self, Status { temp, want, power, rpm }: Status) {
        if self.verbose {
            eprintln!("cpu {temp:3} C  want {want:3}%  fan {power:3}%  {rpm:4} RPM");
        }
        if let Some(path) = &self.status_file {
            let _ = fs::write(path, format!("cpu {temp} C, fan {power}%, {rpm} RPM\n"));
        }
    }
}

fn catch_signals() {
    // SAFETY: the handler only stores to an atomic.
    unsafe {
        let mut action: libc::sigaction = mem::zeroed();
        action.sa_sigaction = on_signal as extern "C" fn(libc::c_int) as usize;
        for signal in [libc::SIGINT, libc::SIGTERM, libc::SIGHUP] {
            libc::sigaction(signal, &action, ptr::null_mut());
        }
    }
}

fn main() -> ExitCode {
    let verbose = env::args().any(|a| a == "-v");

    let lock = match File::create(LOCK) {
        Ok(file) => file,
        Err(e) => {
            eprintln!("{LOCK}: {e} (run as root)");
            return RETRY.into();
        }
    };
    if lock.try_lock().is_err() {
        eprintln!("already running");
        return RETRY.into();
    }

    catch_signals();
    let mut ports = match Ports::open(verbose) {
        Ok(ports) => ports,
        Err(e) => {
            eprintln!("port access: {e}");
            return RETRY.into();
        }
    };
    match run(&mut ports, &CURVE) {
        Ok(()) => ExitCode::SUCCESS,
        Err(Error::Retry(why)) => {
            eprintln!("{why}");
            RETRY.into()
        }
        Err(Error::Unsupported(why)) => {
            eprintln!("{why}");
            UNSUPPORTED.into()
        }
    }
}
