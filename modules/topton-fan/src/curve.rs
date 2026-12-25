// CPU temperature in C, rising.
const TEMP_1: u8 = 40;
const TEMP_2: u8 = 50;
const TEMP_3: u8 = 60;
const TEMP_4: u8 = 70;
const TEMP_5: u8 = 75;
const TEMP_6: u8 = 80;

// Fan power in %, from 30 to 100. FAN_1 applies at TEMP_1 and below, FAN_6 at TEMP_6 and above.
const FAN_1: u8 = 45;
const FAN_2: u8 = 52;
const FAN_3: u8 = 60;
const FAN_4: u8 = 75;
const FAN_5: u8 = 87;
const FAN_6: u8 = 100;

/// The curve above. A mistake in it fails the build.
pub const CURVE: Curve = Curve::new(
    [TEMP_1, TEMP_2, TEMP_3, TEMP_4, TEMP_5, TEMP_6],
    [FAN_1, FAN_2, FAN_3, FAN_4, FAN_5, FAN_6],
);

const POINTS: usize = 6;

pub struct Curve {
    temps: [u8; POINTS],
    fan: [u8; POINTS],
}

impl Curve {
    pub const fn new(temps: [u8; POINTS], fan: [u8; POINTS]) -> Self {
        let mut i = 0;
        while i < POINTS {
            assert!(temps[i] <= 100, "temperatures must not exceed 100 C");
            assert!(fan[i] >= 30 && fan[i] <= 100, "fan power must be between 30 and 100 %");
            assert!(i == 0 || temps[i - 1] < temps[i], "each temperature must be higher than the previous one");
            assert!(i == 0 || fan[i - 1] <= fan[i], "fan power must not drop as temperature rises");
            i += 1;
        }
        Self { temps, fan }
    }

    /// Straight lines between the points. Implausible temperatures give full power.
    pub fn power(&self, temp: u8) -> u8 {
        if temp == 0 || temp > 125 {
            return 100;
        }
        if temp <= self.temps[0] {
            return self.fan[0];
        }
        for i in 1..POINTS {
            if temp <= self.temps[i] {
                let (t0, t1) = (self.temps[i - 1], self.temps[i]);
                let (p0, p1) = (self.fan[i - 1], self.fan[i]);
                return p0 + (u32::from(temp - t0) * u32::from(p1 - p0)).div_ceil(u32::from(t1 - t0)) as u8;
            }
        }
        self.fan[POINTS - 1]
    }
}
