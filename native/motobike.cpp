#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <memory>
#include "motoplayer/Bike.h"
#include "motoplayer/Traffic.h"

using namespace godot;

class MotoBike : public RefCounted {
    GDCLASS(MotoBike, RefCounted)
    std::unique_ptr<motoplayer::Bike> bike;
    std::unique_ptr<motoplayer::Traffic> traffic;
    bool automatic = true;

protected:
    static void _bind_methods() {
        ClassDB::bind_method(D_METHOD("step", "throttle", "front", "rear", "lean", "dt", "grip"), &MotoBike::step);
        ClassDB::bind_method(D_METHOD("get_state"), &MotoBike::get_state);
        ClassDB::bind_method(D_METHOD("recover"), &MotoBike::recover);
        ClassDB::bind_method(D_METHOD("set_automatic", "on"), &MotoBike::set_automatic);
        ClassDB::bind_method(D_METHOD("shift_up"), &MotoBike::shift_up);
        ClassDB::bind_method(D_METHOD("shift_down"), &MotoBike::shift_down);
        ClassDB::bind_method(D_METHOD("keep_on_road", "half_width", "dt"), &MotoBike::keep_on_road);
        ClassDB::bind_method(D_METHOD("set_traffic", "count", "seed"), &MotoBike::set_traffic);
        ClassDB::bind_method(D_METHOD("step_traffic", "dt"), &MotoBike::step_traffic);
        ClassDB::bind_method(D_METHOD("get_traffic"), &MotoBike::get_traffic);
    }

public:
    MotoBike() {
        // PLACEHOLDER profile. NOT the specification of any real motorcycle.
        motoplayer::BikeSpec spec{80, 1.18, 0.60, 0.53, 0.28, 3.7, 2.5, 0.88, {2.8, 1.8, 1.25},
            {{1500, 3.5}, {5000, 4.6}, {7000, 4.2}, {9000, 3.0}},
            1500, 4500, 9000, 0.5, 1100, 700, 0.60, 0.015, 0.65, 1.2};
        bike = std::make_unique<motoplayer::Bike>(spec, 65.0, true);
    }

    void step(double throttle, double front, double rear, double lean, double dt, double grip) {
        if (automatic) {
            if (bike->state().rpm > 7500) bike->shiftUp();
            else if (bike->state().rpm < 3000) bike->shiftDown();
        }
        bike->step({throttle, front, rear, lean}, dt, {grip});
    }

    void set_automatic(bool on) { automatic = on; }
    void shift_up() { bike->shiftUp(); }
    void shift_down() { bike->shiftDown(); }
    void keep_on_road(double half_width, double dt) { bike->keepOnRoad(half_width, dt); }
    bool recover() { return bike->recover(); }

    void set_traffic(int64_t count, int64_t seed) {
        traffic = std::make_unique<motoplayer::Traffic>(static_cast<int>(count), static_cast<uint32_t>(seed));
    }

    bool step_traffic(double dt) {
        if (!traffic) return false;
        traffic->step(dt, bike->state());
        return traffic->collide(*bike);
    }

    // x, y, speed, truck for each vehicle.
    PackedFloat32Array get_traffic() const {
        PackedFloat32Array data;
        if (!traffic) return data;
        for (const motoplayer::Car &c : traffic->cars()) {
            data.push_back(c.x);
            data.push_back(c.y);
            data.push_back(c.speed);
            data.push_back(c.truck ? 1 : 0);
        }
        return data;
    }

    Dictionary get_state() const {
        const motoplayer::State &s = bike->state();
        Dictionary d;
        d["speed"] = s.speed;
        d["lean"] = s.lean;
        d["heading"] = s.heading;
        d["x"] = s.x;
        d["y"] = s.y;
        d["rpm"] = s.rpm;
        d["gear"] = s.gear;
        d["crashed"] = s.crashed;
        return d;
    }
};

static void init_module(ModuleInitializationLevel level) {
    if (level == MODULE_INITIALIZATION_LEVEL_SCENE) {
        GDREGISTER_CLASS(MotoBike);
    }
}

extern "C" GDExtensionBool GDE_EXPORT motoplayer_init(GDExtensionInterfaceGetProcAddress get_proc,
        GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
    GDExtensionBinding::InitObject object(get_proc, library, init);
    object.register_initializer(init_module);
    object.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return object.init();
}
