#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <vector>
#include "motoplayer/Bike.h"

namespace motoplayer {

constexpr double kLanes[4] = {-5.25, -1.75, 1.75, 5.25};

struct Car {
    double x = 0, y = 0, speed = 0, cruise = 0;
    int lane = 0;
    bool truck = false;
    double length() const { return truck ? 8.0 : 4.2; }
};

// One-way traffic on four lanes, kept around the player. Deterministic for a seed.
class Traffic {
public:
    Traffic(int count, std::uint32_t seed) : rng_(seed | 1u) {
        for (int i = 0; i < count; ++i) {
            Car c;
            c.lane = i % 4;
            c.y = kLanes[c.lane];
            c.x = 40 + i * (360.0 / count);
            c.truck = next() % 5 == 0;
            c.speed = c.cruise = 7.0 + next() % 9;  // m/s
            cars_.push_back(c);
        }
    }

    const std::vector<Car>& cars() const { return cars_; }

    void step(double dt, const State& bike) {
        for (Car& c : cars_) {
            double gap = 1000, lead = c.cruise;
            for (const Car& o : cars_) {
                if (&o == &c || o.x <= c.x) continue;
                if (o.lane != c.lane && std::fabs(o.y - kLanes[c.lane]) >= 1.9 && std::fabs(o.y - c.y) >= 2.2) continue;
                const double g = o.x - c.x - (o.length() + c.length()) / 2;
                if (g < gap) { gap = g; lead = o.speed; }
            }
            if (bike.x > c.x && std::fabs(bike.y - c.y) < 1.9) {
                const double g = bike.x - c.x - c.length() / 2 - 1;
                if (g < gap) { gap = g; lead = bike.speed; }
            }
            const double safe = 4 + c.speed * 1.2;
            double accel = (c.cruise - c.speed) * 0.5;
            if (gap < safe) {
                if (gap > 6 && std::fabs(c.y - kLanes[c.lane]) < 0.1) {  // overtake
                    for (int side : {-1, 1}) {
                        const int n = c.lane + side;
                        if (n >= 0 && n < 4 && free(c, n, c.x, 20, bike)) { c.lane = n; break; }
                    }
                }
                accel = std::min(accel, (lead - c.speed) + (gap - safe) * 0.5);
            }
            c.speed = std::max(0.0, c.speed + std::clamp(accel, -8.0, 2.0) * dt);
            if (gap < 2) c.speed = std::min(c.speed, lead * 0.9);
            c.x += c.speed * dt;
            c.y += std::clamp(kLanes[c.lane] - c.y, -2 * dt, 2 * dt);

            if (c.x < bike.x - 60 || c.x > bike.x + 420) {  // recycle
                const double x = c.x < bike.x ? bike.x + 250 + next() % 150 : bike.x - 55;
                const int n = next() % 4;
                if (free(c, n, x, 35, bike)) {
                    c.x = x;
                    c.lane = n;
                    c.y = kLanes[n];
                    c.speed = c.cruise;
                }
            }
        }
    }

    // Returns true when a vehicle touched the bike.
    bool collide(Bike& bike) const {
        const State s = bike.state();
        if (s.crashed) return false;
        for (const Car& c : cars_) {
            const double dx = s.x - c.x, dy = s.y - c.y;
            const double reach = c.length() / 2 + 1.0, width = (c.truck ? 1.2 : 0.9) + 0.3;
            if (std::fabs(dx) >= reach || std::fabs(dy) >= width) continue;
            const double diff = std::fabs(s.speed - c.speed);
            if (std::fabs(dx) > c.length() / 2)  // front or rear
                bike.collide(c.speed, c.x + std::copysign(reach, dx), s.y, diff > 4);
            else  // side
                bike.collide(std::max(0.0, s.speed - 1), s.x, c.y + std::copysign(width, dy), diff > 9);
            return true;
        }
        return false;
    }

private:
    bool free(const Car& self, int lane, double x, double margin, const State& bike) const {
        for (const Car& o : cars_)
            if (&o != &self && (o.lane == lane || std::fabs(o.y - kLanes[lane]) < 1.9) && std::fabs(o.x - x) < margin)
                return false;
        return !(std::fabs(bike.y - kLanes[lane]) < 1.9 && std::fabs(bike.x - x) < margin);
    }
    std::uint32_t next() {
        rng_ ^= rng_ << 13;
        rng_ ^= rng_ >> 17;
        rng_ ^= rng_ << 5;
        return rng_;
    }
    std::uint32_t rng_;
    std::vector<Car> cars_;
};

}  // namespace motoplayer
