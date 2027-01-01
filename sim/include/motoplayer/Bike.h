#pragma once
#include <vector>

namespace motoplayer {

struct TorquePoint { double rpm, nm; };

struct BikeSpec {
    double bikeKg, wheelbaseM, cgHeightM, cgToRearM, wheelRadiusM;
    double primary, finalDrive, efficiency;
    std::vector<double> gears;
    std::vector<TorquePoint> torque;  // ascending rpm
    double idleRpm, launchRpm, redlineRpm, engineBrakeNm;
    double frontBrakeN, rearBrakeN, cdA, rollCoeff;
    double maxLeanRad, leanRateRad;
};

struct Surface { double grip; };
constexpr Surface kDry{1.0}, kWet{0.6}, kSnow{0.25};  // tuning values, not measurements

struct Input { double throttle = 0, frontBrake = 0, rearBrake = 0, lean = 0; };

struct State {
    double speed = 0, accel = 0, lean = 0, heading = 0, x = 0, y = 0, distance = 0;
    double rpm = 0, frontLoadN = 0;
    int gear = 1;
    bool wheelspin = false, frontLocked = false, rearLocked = false, crashed = false;
};

class Bike {
public:
    Bike(BikeSpec spec, double riderKg, bool abs);
    void step(const Input& in, double dt, Surface surface);
    void shiftUp();
    bool shiftDown();  // refused if it would over-rev
    bool recover();    // only once a crashed bike has stopped
    const State& state() const { return s_; }
private:
    void substep(const Input& in, double dt, double grip);
    double wheelRpm(int gear) const;
    double torqueAt(double rpm) const;
    BikeSpec spec_;
    double mass_;
    bool abs_;
    double front_ = 0, rear_ = 0, lockTime_ = 0;
    State s_;
};

}  // namespace motoplayer
