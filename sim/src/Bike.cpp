#include "motoplayer/Bike.h"
#include <algorithm>
#include <cmath>
#include <utility>

namespace motoplayer {
namespace {
constexpr double kG = 9.81, kAir = 1.2, kPi = 3.14159265358979323846;
double safe(double v, double lo, double hi) { return std::isfinite(v) ? std::clamp(v, lo, hi) : 0.0; }
double approach(double v, double target, double d) { return v + std::clamp(target - v, -d, d); }
}

Bike::Bike(BikeSpec spec, double riderKg, bool abs)
    : spec_(std::move(spec)), mass_(spec_.bikeKg + riderKg), abs_(abs) {
    s_.rpm = spec_.idleRpm;
    s_.frontLoadN = mass_ * kG * spec_.cgToRearM / spec_.wheelbaseM;
}

double Bike::wheelRpm(int gear) const {
    return s_.speed / spec_.wheelRadiusM * spec_.primary * spec_.gears[gear - 1] * spec_.finalDrive * 30.0 / kPi;
}

double Bike::torqueAt(double rpm) const {
    const auto& t = spec_.torque;
    if (rpm <= t.front().rpm) return t.front().nm;
    for (size_t i = 1; i < t.size(); ++i)
        if (rpm <= t[i].rpm)
            return t[i - 1].nm + (t[i].nm - t[i - 1].nm) * (rpm - t[i - 1].rpm) / (t[i].rpm - t[i - 1].rpm);
    return t.back().nm;
}

void Bike::shiftUp() { if (s_.gear < static_cast<int>(spec_.gears.size())) ++s_.gear; }

bool Bike::shiftDown() {
    if (s_.gear <= 1 || wheelRpm(s_.gear - 1) > spec_.redlineRpm) return false;
    --s_.gear;
    return true;
}

bool Bike::recover() {
    if (!s_.crashed || s_.speed > 0) return false;
    s_.crashed = false;
    s_.lean = front_ = rear_ = lockTime_ = 0;
    s_.gear = 1;
    return true;
}

void Bike::step(const Input& in, double dt, Surface surface) {
    dt = safe(dt, 0.0, 0.1);
    if (dt <= 0) return;
    const int n = static_cast<int>(std::ceil(dt * 240.0));
    for (int i = 0; i < n; ++i) substep(in, dt / n, safe(surface.grip, 0.05, 1.5));
}

void Bike::substep(const Input& in, double dt, double grip) {
    const double L = spec_.wheelbaseM, h = spec_.cgHeightM, b = spec_.cgToRearM, weight = mass_ * kG;
    s_.wheelspin = s_.frontLocked = s_.rearLocked = false;

    if (s_.crashed) {
        s_.accel = s_.speed > 0 ? -0.7 * grip * kG : 0;
    } else {
        const double throttle = safe(in.throttle, 0, 1);
        front_ = approach(front_, safe(in.frontBrake, 0, 1), 6 * dt);
        rear_ = approach(rear_, safe(in.rearBrake, 0, 1), 6 * dt);

        // Lean: rider demand, limited at walking pace by a 2.5 m turning radius.
        const double limit = std::min(spec_.maxLeanRad, std::atan(s_.speed * s_.speed / (kG * 2.5)));
        s_.lean = approach(s_.lean, safe(in.lean, -1, 1) * limit, spec_.leanRateRad * dt);
        const double lateral = std::tan(std::fabs(s_.lean)) / grip;  // share of grip used
        if (lateral > 1.0) s_.crashed = true;
        const double longitudinal = std::sqrt(std::max(0.0, 1 - lateral * lateral));

        const double frontN = std::clamp(mass_ * (kG * b - s_.accel * h) / L, 0.0, weight);
        const double rearN = weight - frontN;
        s_.frontLoadN = frontN;

        const double wr = wheelRpm(s_.gear);
        const double ratio = spec_.primary * spec_.gears[s_.gear - 1] * spec_.finalDrive;
        s_.rpm = std::clamp(std::max(wr, spec_.idleRpm + throttle * (spec_.launchRpm - spec_.idleRpm)),
                            spec_.idleRpm, spec_.redlineRpm);
        double drive = wr >= spec_.redlineRpm ? 0 : throttle * torqueAt(s_.rpm) * ratio * spec_.efficiency / spec_.wheelRadiusM;
        const double rearGrip = grip * rearN * longitudinal;
        if (drive > rearGrip) { drive = rearGrip * 0.85; s_.wheelspin = true; }
        drive = std::min(drive, weight * b / h);  // wheelie limit
        const double engine = (s_.speed > 0 && wr > spec_.idleRpm) ? (1 - throttle) * spec_.engineBrakeNm * ratio / spec_.wheelRadiusM : 0;

        double fb = front_ * spec_.frontBrakeN, rb = rear_ * spec_.rearBrakeN;
        const double frontGrip = grip * frontN * longitudinal;
        if (s_.speed > 1 && fb > frontGrip) {
            if (abs_) fb = frontGrip;
            else {
                s_.frontLocked = true;
                lockTime_ += dt;
                if (lockTime_ > (std::fabs(s_.lean) > 0.15 ? 0.05 : 0.25)) s_.crashed = true;
                fb = frontGrip * 0.8;
            }
        } else lockTime_ = 0;
        if (s_.speed > 1 && rb > rearGrip) {
            s_.rearLocked = !abs_;
            rb = rearGrip * (abs_ ? 1.0 : 0.8);
        }
        const double brake = std::min(fb + rb + engine, weight * (L - b) / h);  // stoppie limit
        const double drag = 0.5 * kAir * spec_.cdA * s_.speed * s_.speed;
        const double roll = s_.speed > 0 ? spec_.rollCoeff * weight : 0;
        s_.accel = (drive - brake - drag - roll) / mass_;
    }

    if (s_.speed <= 0 && s_.accel < 0) s_.accel = 0;
    s_.speed = std::max(0.0, s_.speed + s_.accel * dt);
    const double yawRate = s_.speed > 0.5 && !s_.crashed ? kG * std::tan(s_.lean) / s_.speed : 0;
    s_.heading += yawRate * dt;
    s_.x += s_.speed * std::cos(s_.heading) * dt;
    s_.y += s_.speed * std::sin(s_.heading) * dt;
    s_.distance += s_.speed * dt;
}

}  // namespace motoplayer
