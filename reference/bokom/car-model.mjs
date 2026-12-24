// Readable rewrite of the driving model inside bokom-offline.html.
// It is the reference for porting: car-model.test.mjs checks it against the
// original minified code, so change neither without the other.
//
// Units: metres, seconds, radians, newtons. Heading 0 faces -Z, +X is right.
// This is a "bicycle" model: one front and one rear tyre, rear-wheel drive.

const clamp = (v, lo, hi) => (v < lo ? lo : v > hi ? hi : v);

export const CAR = {
  mass: 1420,
  yawInertia: 2150,
  frontAxle: 1.27, // centre of mass to front axle
  rearAxle: 1.38,
  weightTransfer: 0.19,
  wheelRadius: 0.315,
  wheelInertia: 95, // expressed as mass at the tyre surface
  gears: [3.6, 2.25, 1.62, 1.24, 1],
  finalDrive: 3.35,
  shiftUpSpeed: [0, 13, 22, 31, 41],
  shiftDownSpeed: [0, 8, 16, 25, 34],
};

export const SUBSTEP_HZ = 480;

// Grip rises quickly, peaks, then falls only gently. That long flat tail is
// what makes a slide easy to hold.
export const tyre = (slip) => Math.sin(1.5 * Math.atan(8.5 * slip));

export const engineTorque = (rpm) =>
  330 * clamp(0.55 + 0.45 * Math.sin(clamp((rpm - 700) / 5600, 0, 1.18) * Math.PI * 0.86), 0.2, 1);

export function createCar() {
  return {
    x: 0, z: 0, yaw: 0,
    vx: 0, vy: 0, // forward and sideways speed in the car's own frame
    yawRate: 0,
    wheelSpeed: 0, // rear tyre surface speed, m/s
    steer: 0, throttle: 0, brake: 0, handbrake: false,
    gear: 0, rpm: 900, shiftTimer: 0, shifted: 0,
    ax: 0, ay: 0,
    driftAngle: 0, rearSlip: 0, wheelspin: 0, speed: 0,
  };
}

// input: { steer: -1..1, throttle: 0..1, brake: 0..1, handbrake, reverse }
// grip: 0.76 to 0.82 on Bokom's snowy roads, times 0.82 off the road.
export function stepCar(car, input, grip, dt) {
  const { mass, yawInertia, frontAxle, rearAxle, weightTransfer, wheelRadius, wheelInertia, gears, finalDrive } = CAR;
  const wheelbase = frontAxle + rearAxle;
  const g = 9.81;
  const steps = Math.max(1, Math.ceil(dt * SUBSTEP_HZ));
  const h = dt / steps;

  car.throttle += clamp(input.throttle - car.throttle, -dt * 7, dt * 5);
  car.brake += clamp(input.brake - car.brake, -dt * 9, dt * 6);
  car.handbrake = input.handbrake;

  for (let i = 0; i < steps; i++) {
    const moving = clamp((car.vx - 3) / 6, 0, 1);
    const direction = car.vx < -0.5 ? -1 : 1;
    // 0 = gripping, 1 = fully sideways. Drives every assist below.
    const drifting = clamp((Math.abs(car.driftAngle) - 0.07) / 0.16, 0, 1) * moving;

    // Assist 1: the front wheels counter-steer into the slide by themselves.
    const travel = Math.atan2(car.vy + frontAxle * car.yawRate, Math.max(2, Math.abs(car.vx))) * moving;
    const lock = (0.56 / (1 + Math.max(0, car.vx - 5) * 0.052)) * (1 - drifting) + 0.4 * drifting;
    const steerTarget = clamp(input.steer * lock + travel * (0.35 + 0.55 * drifting), -0.74, 0.74);
    car.steer += clamp(steerTarget - car.steer, -h * 5.2, h * 5.2);

    const loadFront = (mass * g * rearAxle) / wheelbase - mass * car.ax * weightTransfer;
    const loadRear = (mass * g * frontAxle) / wheelbase + mass * car.ax * weightTransfer;
    const rollSpeed = Math.max(3, Math.abs(car.vx));

    // Front tyre: sideways force, reduced while braking.
    const slipFront = Math.atan2(car.vy + frontAxle * car.yawRate, rollSpeed) - car.steer * direction;
    const frontSide =
      -grip * 1.05 * loadFront * tyre(slipFront) * Math.sqrt(1 - (car.brake * 0.62) ** 2);
    const frontBrake = car.brake * grip * loadFront * 0.72;

    // Engine and gearbox.
    const ratio = gears[car.gear] * finalDrive;
    car.rpm = Math.max(850, (Math.abs(car.wheelSpeed) / wheelRadius) * ratio * 9.549);
    const connected = car.shiftTimer > 0 || car.rpm > 7000 ? 0 : 1;
    car.shiftTimer -= h;
    // Assist 2: traction control that allows far more wheelspin mid-drift.
    const traction = clamp(1 - (car.wheelspin - (0.3 + 0.5 * drifting)) * 5, 0, 1);
    let drive = input.reverse
      ? -3800 * car.brake
      : ((car.throttle * connected * traction * engineTorque(car.rpm) * ratio) / wheelRadius) * 0.98;
    if (input.handbrake) drive = 0;
    else if (!input.reverse)
      drive -= ((1 - car.throttle) * car.rpm * 0.11 * Math.sign(car.wheelSpeed) * gears[car.gear]) / 2;

    // Rear tyre: drive and cornering share one grip budget.
    const slipLong = (car.wheelSpeed - car.vx) / rollSpeed;
    const slipSide = (car.vy - rearAxle * car.yawRate) / rollSpeed;
    const slipTotal = Math.hypot(slipLong, slipSide) + 1e-5;
    const rearGrip = grip * loadRear * tyre(slipTotal);
    const rearLong = (rearGrip * slipLong) / slipTotal;
    const rearSide = (-rearGrip * slipSide) / slipTotal;

    const rearBrake = (input.reverse ? 0 : car.brake * grip * loadRear * 0.45) + (input.handbrake ? 11000 : 0);
    car.wheelSpeed += ((drive - rearLong) / wheelInertia) * h;
    const brakeStep = (rearBrake / wheelInertia) * h;
    car.wheelSpeed =
      Math.abs(car.wheelSpeed) < brakeStep ? 0 : car.wheelSpeed - Math.sign(car.wheelSpeed) * brakeStep;
    car.wheelspin = slipLong;
    car.rearSlip = slipTotal;

    const rolling = Math.sign(car.vx) * Math.min(1, Math.abs(car.vx));
    const drag =
      0.42 * car.vx * Math.abs(car.vx) + 130 * rolling + (input.reverse ? 0 : frontBrake * rolling);
    const forceLong = rearLong - frontSide * Math.sin(car.steer) - drag;
    const forceSide = frontSide * Math.cos(car.steer) + rearSide;

    car.driftAngle = Math.atan2(car.vy, Math.max(1.5, Math.abs(car.vx))) * moving;
    // Assist 3: past about 35 degrees the car is pushed back, so it rarely spins.
    const over = Math.max(0, Math.abs(car.driftAngle) - 0.62) * Math.sign(car.driftAngle);
    let yawTorque =
      frontAxle * frontSide * Math.cos(car.steer) - rearAxle * rearSide +
      over * yawInertia * 26 - car.yawRate * yawInertia * (0.5 + 1.5 * drifting);
    if (Math.abs(over) > 0 && Math.sign(car.yawRate) === -Math.sign(car.driftAngle))
      yawTorque -= car.yawRate * yawInertia * 4;

    const accLong = forceLong / mass;
    const accSide = forceSide / mass;
    car.vx += (accLong + car.vy * car.yawRate) * h;
    car.vy += (accSide - car.vx * car.yawRate) * h;
    car.yawRate += (yawTorque / yawInertia) * h;

    if (Math.abs(car.vx) < 3) {
      const settle = Math.exp(-h * (3 - Math.abs(car.vx)) * 5);
      car.vy *= settle;
      car.yawRate *= Math.abs(car.vx) < 0.4 ? settle : 1;
    }
    // Assist 4: a small free push so drifting on the gas does not kill speed.
    car.vx += drifting * car.throttle * 1.7 * h;

    car.ax += (accLong - car.ax) * h * 12;
    car.ay += (accSide - car.ay) * h * 12;
    car.yaw += car.yawRate * h;
    const s = Math.sin(car.yaw);
    const c = Math.cos(car.yaw);
    car.x += (car.vx * s + car.vy * c) * h;
    car.z += (-car.vx * c + car.vy * s) * h;
  }

  car.speed = Math.hypot(car.vx, car.vy);
  if (car.shiftTimer <= 0 && !input.handbrake) {
    const rpmInLower = (car.wheelSpeed / wheelRadius) * gears[car.gear - 1] * finalDrive * 9.549;
    if (car.rpm > 6600 && car.gear < 4 && car.vx > CAR.shiftUpSpeed[car.gear] * 0.62) {
      car.gear++; car.shiftTimer = 0.16; car.shifted = 1;
    } else if (car.gear > 0 && rpmInLower < 4300 && car.vx < CAR.shiftDownSpeed[car.gear]) {
      car.gear--; car.shiftTimer = 0.1; car.shifted = -1;
    }
  }
}
