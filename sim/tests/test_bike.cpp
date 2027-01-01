#include "motoplayer/Bike.h"
#include <cmath>
#include <cstdio>
#include <limits>

using namespace motoplayer;
static int failures = 0;
#define CHECK(c) do { if (!(c)) { std::printf("FAIL line %d: %s\n", __LINE__, #c); ++failures; } } while (0)

// PLACEHOLDER test profiles. These are NOT the specifications of any real motorcycle.
static BikeSpec commuter() {
    return {80, 1.18, 0.60, 0.53, 0.28, 3.7, 2.5, 0.88, {2.8, 1.8, 1.25},
            {{1500, 3.5}, {5000, 4.6}, {7000, 4.2}, {9000, 3.0}},
            1500, 4500, 9000, 0.5, 1100, 700, 0.60, 0.015, 0.65, 1.2};
}
static BikeSpec sport() {
    return {140, 1.33, 0.62, 0.66, 0.30, 3.0, 3.2, 0.90, {2.8, 1.9, 1.5, 1.3, 1.15, 1.05},
            {{1500, 8}, {4000, 12}, {7500, 15}, {10500, 12}},
            1500, 5000, 10500, 1.0, 2200, 1000, 0.45, 0.015, 0.80, 1.8};
}
static void run(Bike& b, Input in, double sec, Surface s = kDry, bool autoShift = true) {
    for (int i = 0; i < static_cast<int>(sec * 60); ++i) {
        if (autoShift && b.state().rpm > 7500 && in.throttle > 0) b.shiftUp();
        b.step(in, 1.0 / 60, s);
    }
}
static double stopDistance(Surface s) {
    Bike b(commuter(), 65, true);
    run(b, {1}, 15);
    const double v = b.state().speed, d = b.state().distance;
    run(b, {0, 1, 1}, 30, s);
    CHECK(b.state().speed == 0 && !b.state().crashed);
    CHECK(v > 10);
    return b.state().distance - d;
}

int main() {
    Bike c(commuter(), 65, true), s(sport(), 65, true), heavy(commuter(), 110, true);
    run(c, {1}, 5); run(s, {1}, 5); run(heavy, {1}, 5);
    CHECK(s.state().speed > c.state().speed);
    CHECK(c.state().speed > heavy.state().speed);
    run(c, {1}, 60); run(s, {1}, 60);
    CHECK(c.state().speed > 13 && c.state().speed < 30);
    CHECK(s.state().speed > c.state().speed + 5);

    const double dry = stopDistance(kDry), wet = stopDistance(kWet), snow = stopDistance(kSnow);
    CHECK(wet > dry * 1.2);
    CHECK(snow > wet * 1.5);

    Bike noAbs(commuter(), 65, false), abs(commuter(), 65, true);
    run(noAbs, {1}, 15); run(abs, {1}, 15);
    const double staticFront = abs.state().frontLoadN;
    run(noAbs, {0, 1}, 1, kWet); run(abs, {0, 1}, 1, kWet);
    CHECK(noAbs.state().crashed);
    CHECK(!abs.state().crashed);
    CHECK(abs.state().frontLoadN > staticFront);  // weight moves forward
    run(noAbs, {}, 10, kWet);
    CHECK(noAbs.recover() && !noAbs.state().crashed);

    Bike onDry(commuter(), 65, true), onSnow(commuter(), 65, true);
    run(onDry, {1}, 10); run(onSnow, {1}, 10);
    run(onDry, {0.3, 0, 0, 0.5}, 2, kDry); run(onSnow, {0.3, 0, 0, 0.5}, 2, kSnow);
    CHECK(!onDry.state().crashed && std::fabs(onDry.state().heading) > 0.1);
    CHECK(onSnow.state().crashed);

    Bike g(commuter(), 65, true);
    run(g, {1}, 20, kDry, false);  // held in first gear
    CHECK(g.state().rpm <= 9000);
    const double first = g.state().speed;
    run(g, {1}, 20);
    CHECK(g.state().speed > first * 1.3);
    CHECK(!g.shiftDown() || !g.shiftDown());  // over-rev protection

    const double nan = std::numeric_limits<double>::quiet_NaN();
    Bike bad(commuter(), 65, true);
    bad.step({nan, nan, nan, nan}, 1.0 / 60, kDry);
    bad.step({1}, nan, kDry);
    CHECK(std::isfinite(bad.state().speed) && std::isfinite(bad.state().x));
    bad.step({1}, 1000, kDry);  // huge timestep is capped
    CHECK(bad.state().distance < 1);

    std::printf("stop distance m: dry %.1f wet %.1f snow %.1f\n", dry, wet, snow);
    std::printf("top km/h: commuter %.0f sport %.0f\n", c.state().speed * 3.6, s.state().speed * 3.6);
    std::printf("%s (%d failures)\n", failures ? "FAILED" : "PASSED", failures);
    return failures ? 1 : 0;
}
