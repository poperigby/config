// Gyro steering: tilt a Steam Controller like a wheel to steer while in a vehicle.
//
// A sensor thread reads the controller's own HID reports, which arrive alongside Steam Input's
// use of the same controller. The script thread tells it whether the player is driving, and
// puts the tilt on the left stick's horizontal axis, which steers a vehicle.

#include <pengvin_mod.hpp>

#include <fcntl.h>
#include <linux/hidraw.h>
#include <poll.h>
#include <stdio.h>
#include <sys/ioctl.h>

#include <algorithm>
#include <atomic>
#include <chrono>
#include <filesystem>
#include <fstream>
#include <string>
#include <thread>

namespace {

constexpr uint8_t set_settings_report = 0x87;
constexpr uint8_t imu_setting = 48;
constexpr uint16_t imu_raw_accel_and_gyro = 0x18;

constexpr float degrees = 3.14159265f / 180.0f;

int64_t now_ms() {
    using namespace std::chrono;
    return duration_cast<milliseconds>(steady_clock::now().time_since_epoch()).count();
}

std::atomic<bool> driving{false};
// Tilt in radians, positive with the right side down, and when it was measured.
std::atomic<float> tilt{0.0f};
std::atomic<int64_t> tilt_at{0};

void set_imu(int fd, uint16_t mode) {
    uint8_t report[64] = {1, set_settings_report, 3, imu_setting, uint8_t(mode & 0xFF), uint8_t(mode >> 8)};
    ioctl(fd, HIDIOCSFEATURE(sizeof report), report);
}

// Every interface of a wired, wireless or Bluetooth Steam Controller.
std::vector<pollfd> open_controllers() {
    std::vector<pollfd> found;
    std::error_code error;
    for (const auto &entry : std::filesystem::directory_iterator("/sys/class/hidraw", error)) {
        std::ifstream uevent(entry.path() / "device/uevent");
        std::string line;
        while (std::getline(uevent, line)) {
            if (line.find("HID_ID=") != 0 || (line.find(":000028DE:00001302") == std::string::npos &&
                                              line.find(":000028DE:00001303") == std::string::npos &&
                                              line.find(":000028DE:00001304") == std::string::npos))
                continue;
            const std::string node = "/dev/" + entry.path().filename().string();
            const int fd = open(node.c_str(), O_RDWR | O_NONBLOCK | O_CLOEXEC);
            if (fd >= 0)
                found.push_back({fd, POLLIN, 0});
        }
    }
    return found;
}

// The direction of "up" in the controller's frame. The gyro turns it, and the accelerometer
// pulls it back, so that shakes and the car's own jolts barely move it.
struct Gravity {
    float x = 0, y = 0, z = 1;

    void update(const float accel[3], const float rate[3], float dt) {
        const float nx = x + (y * rate[2] - z * rate[1]) * dt;
        const float ny = y + (z * rate[0] - x * rate[2]) * dt;
        const float nz = z + (x * rate[1] - y * rate[0]) * dt;
        const float length = hypotf(hypotf(accel[0], accel[1]), accel[2]);
        // Half a second to settle, and only from readings close to 1 g.
        const float pull = length > 0.75f && length < 1.25f ? std::min(dt / 0.5f, 1.0f) : 0.0f;
        x = nx + (accel[0] / std::max(length, 0.01f) - nx) * pull;
        y = ny + (accel[1] / std::max(length, 0.01f) - ny) * pull;
        z = nz + (accel[2] / std::max(length, 0.01f) - nz) * pull;
        const float norm = std::max(hypotf(hypotf(x, y), z), 0.01f);
        x /= norm, y /= norm, z /= norm;
    }

    // Independent of how far the controller is pitched towards the player.
    float roll() const { return atan2f(-x, hypotf(y, z)); }
};

// What the other threads have seen, for tick() to report.
std::atomic<int> controllers_open{0}, samples_seen{0}, pad_calls{0}, pad_connected_calls{0}, pad_driven{0};

void read_sensor(std::stop_token stop) {
    std::vector<pollfd> controllers;
    Gravity gravity;
    int active = -1;
    uint32_t stamp = 0;
    int64_t fresh_at = 0, asked_at = 0, scanned_at = 0;
    bool enabled_by_us = false;

    while (!stop.stop_requested()) {
        const int64_t now = now_ms();
        if (now - fresh_at > 2000 && now - scanned_at > 2000) {
            for (const pollfd &c : controllers)
                close(c.fd);
            controllers = open_controllers();
            controllers_open = int(controllers.size());
            active = -1;
            scanned_at = now;
        }
        if (poll(controllers.data(), controllers.size(), 50) > 0) {
            for (pollfd &c : controllers) {
                if (c.revents & (POLLERR | POLLHUP)) {
                    c.events = 0;
                    continue;
                }
                uint8_t r[128];
                ssize_t length;
                while ((length = read(c.fd, r, sizeof r)) > 0) {
                    if (length < 46 || (r[0] != 0x42 && r[0] != 0x45 && r[0] != 0x47))
                        continue;
                    active = c.fd;
                    // The sensor's timestamp stands still while the sensor is off.
                    uint32_t next = 0;
                    memcpy(&next, r + (r[0] == 0x47 ? 32 : 30), r[0] == 0x47 ? 2 : 4);
                    if (next == stamp)
                        continue;
                    stamp = next;

                    int16_t raw[6];
                    memcpy(raw, r + 34, sizeof raw);
                    float accel[3], rate[3];
                    for (int axis = 0; axis < 3; ++axis) {
                        accel[axis] = raw[axis] / 16384.0f;
                        rate[axis] = raw[axis + 3] / 32768.0f * 2000.0f * degrees;
                    }
                    const int64_t at = now_ms();
                    if (at - fresh_at > 100) {
                        gravity = {accel[0], accel[1], accel[2]};
                    } else {
                        gravity.update(accel, rate, (at - fresh_at) / 1000.0f);
                    }
                    fresh_at = at;
                    ++samples_seen;
                    tilt = gravity.roll();
                    tilt_at = at;
                }
            }
        }
        // Steam leaves the sensor off unless its layout uses the gyro.
        if (active >= 0 && driving && now - fresh_at > 200 && now - asked_at > 500) {
            set_imu(active, imu_raw_accel_and_gyro);
            enabled_by_us = true;
            asked_at = now;
        } else if (active >= 0 && !driving && enabled_by_us) {
            set_imu(active, 0);
            enabled_by_us = false;
        }
    }
    if (active >= 0 && enabled_by_us)
        set_imu(active, 0);
    for (const pollfd &c : controllers)
        close(c.fd);
}

std::jthread sensor;
pengvin_config_id_t lock_setting, deadzone_setting, invert_setting;
uint64_t player_ped, in_vehicle;

// The settings, as the input thread reads them.
std::atomic<float> lock_angle{45.0f * degrees}, deadzone_angle{2.0f * degrees};
std::atomic<bool> inverted{false};

// What the tilt asks of the left stick, from -1 to 1; 0 when level, out of a vehicle or without
// a fresh reading.
float steering() {
    if (!driving || now_ms() - tilt_at > 100)
        return 0.0f;
    const float angle = tilt, deadzone = deadzone_angle, lock = lock_angle;
    const float steer = std::clamp((fabsf(angle) - deadzone) / std::max(lock - deadzone, degrees), 0.0f, 1.0f);
    return copysignf(inverted ? -steer : steer, angle);
}

// Says when something changes, which is what the log is for.
void report() {
    static int controllers = -1, samples = 0, calls = 0, connected = 0, driven = 0;
    static bool was_driving = false;
    if (controllers_open != controllers) {
        controllers = controllers_open;
        pengvin::log(("controllers with a gyro found: " + std::to_string(controllers)).c_str());
    }
    if (samples == 0 && samples_seen > 0)
        pengvin::log("the gyro is sending readings");
    samples = samples_seen;
    if (calls == 0 && pad_calls > 0)
        pengvin::log("the game's pad is being offered to this mod");
    calls = pad_calls;
    if (connected == 0 && pad_connected_calls > 0)
        pengvin::log("the pad has a player's seat");
    connected = pad_connected_calls;
    if (driven == 0 && pad_driven > 0)
        pengvin::log("the left stick is being steered by the tilt");
    driven = pad_driven;
    if (driving != was_driving) {
        was_driving = driving;
        pengvin::log(driving ? "in a vehicle" : "out of a vehicle");
    }
}

uint32_t tick() {
    uint64_t out[4] = {};
    if (!player_ped) {
        player_ped = pengvin::native("PLAYER::PLAYER_PED_ID");
        in_vehicle = pengvin::native("PED::IS_PED_IN_ANY_VEHICLE");
        if (!player_ped || !in_vehicle) {
            pengvin::log("this build of the game lacks a native that gyro steering needs");
            return 60000;
        }
    }

    report();

    const auto &config = pengvin::host->config;
    lock_angle = float(config.get_float(config.ctx, lock_setting)) * degrees;
    deadzone_angle = float(config.get_float(config.ctx, deadzone_setting)) * degrees;
    inverted = config.get_bool(config.ctx, invert_setting);

    bool in_car = false;
    if (pengvin::invoke(player_ped, {}, out)) {
        const uint64_t ped = out[0];
        in_car = pengvin::invoke(in_vehicle, {ped, 0}, out) && (out[0] & 0xFF);
    }
    driving = in_car;
    return 0;
}

// Runs on the input thread before the title reads the pad. The tilt takes the stick's place when
// it asks for more than the stick does, so the stick still works.
uint32_t on_gamepad(uintptr_t, uint32_t, bool connected, pengvin_pad_t *pad) {
    ++pad_calls;
    if (!connected)
        return 0;
    ++pad_connected_calls;
    const float steer = steering();
    if (fabsf(steer) > fabsf(pad->left_x)) {
        pad->left_x = steer;
        ++pad_driven;
    }
    return 0;
}

void shutdown(uintptr_t) {
    sensor = {};
}

} // namespace

extern "C" PENGVIN_MOD_EXPORT bool pengvin_mod_entry(const pengvin_host_api_t *host,
                                                     pengvin_mod_callbacks_t *callbacks) {
    if (!pengvin::start_tick(host, callbacks, tick))
        return false;
    const auto &config = host->config;
    lock_setting = config.register_float(config.ctx, pengvin::utf8("lock_angle"), pengvin::utf8("Tilt for full lock"),
                                         pengvin::utf8("Degrees of tilt that turn the wheel all the way."), 45.0, 15.0,
                                         90.0, 5.0, nullptr, 0);
    deadzone_setting = config.register_float(config.ctx, pengvin::utf8("deadzone"), pengvin::utf8("Deadzone"),
                                             pengvin::utf8("Degrees of tilt that are ignored."), 2.0, 0.0, 10.0, 0.5,
                                             nullptr, 0);
    invert_setting = config.register_bool(config.ctx, pengvin::utf8("invert"), pengvin::utf8("Invert steering"),
                                          pengvin::utf8("Swap left and right."), false, nullptr, 0);
    callbacks->on_gamepad = on_gamepad;
    callbacks->shutdown = shutdown;
    sensor = std::jthread(read_sensor);
    return true;
}
