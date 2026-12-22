#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/vector2.hpp>

#include <cmath>
#include <vector>

using namespace godot;

namespace {

inline double wrap_delta(double d, double extent) {
    const double half = extent * 0.5;
    double r = std::fmod(d + half, extent);
    if (r < 0.0) {
        r += extent;
    }
    r -= half;
    return r;
}

} // namespace

class ProtoNative : public RefCounted {
    GDCLASS(ProtoNative, RefCounted)

protected:
    static void _bind_methods();

public:
    // Builds the spatial hash + pair list in C++, computes LJ forces for all
    // pairs in the 3x3 neighbourhood and returns [accel, contact_pairs].
    // Pair and contact ordering matches the GDScript reference path.
    Array compute_pair_forces(
            int n,
            const PackedVector2Array &pos,
            const PackedFloat32Array &radii,
            const PackedFloat32Array &masses,
            const PackedInt32Array &kinds,
            const PackedInt32Array &ids,
            float range_sq,
            int cols,
            int rows,
            float width,
            float height,
            bool wrap,
            float force_strength,
            float effect_range,
            float lj_softening,
            float lj_switch_fraction,
            const PackedFloat32Array &well_flat,
            const PackedFloat32Array &kind_radius,
            int kind_count,
            float agg_link_factor,
            int lipid_kind,
            float lipid_other_scale) {
        PackedVector2Array accel;
        accel.resize(n);
        PackedInt32Array contacts;
        if (n <= 1 || cols <= 0 || rows <= 0) {
            Array out;
            out.push_back(accel);
            out.push_back(contacts);
            return out;
        }
        const double rsq = static_cast<double>(range_sq);
        const int cells = cols * rows;
        std::vector<std::vector<int>> buckets(static_cast<size_t>(cells));
        for (int i = 0; i < n; ++i) {
            const Vector2 p = pos[i];
            const int cx = static_cast<int>(std::floor(static_cast<double>(p.x) / rsq));
            const int cy = static_cast<int>(std::floor(static_cast<double>(p.y) / rsq));
            const int key = cy * cols + cx;
            if (key >= 0 && key < cells) {
                buckets[static_cast<size_t>(key)].push_back(i);
            }
        }
        const double width_d = width;
        const double height_d = height;
        const double soften = lj_softening;
        const double switch_frac = lj_switch_fraction;
        const double fs = force_strength;
        const double er = effect_range;
        const double r_switch = er * switch_frac;
        const double switch_denom = std::fmax(0.0001, er - r_switch);
        const double inv_root = 1.0 / std::pow(2.0, 1.0 / 6.0);
        for (int i = 0; i < n; ++i) {
            const Vector2 pi = pos[i];
            const int cell_x = static_cast<int>(std::floor(static_cast<double>(pi.x) / rsq));
            const int cell_y = static_cast<int>(std::floor(static_cast<double>(pi.y) / rsq));
            for (int oy = -1; oy <= 1; ++oy) {
                for (int ox = -1; ox <= 1; ++ox) {
                    int cx = cell_x + ox;
                    int cy = cell_y + oy;
                    if (wrap) {
                        cx = ((cx % cols) + cols) % cols;
                        cy = ((cy % rows) + rows) % rows;
                    } else if (cx < 0 || cy < 0 || cx >= cols || cy >= rows) {
                        continue;
                    }
                    const int key = cy * cols + cx;
                    if (key < 0 || key >= cells) {
                        continue;
                    }
                    const std::vector<int> &bucket = buckets[static_cast<size_t>(key)];
                    for (int j : bucket) {
                        if (j <= i) {
                            continue;
                        }
                        double dx = static_cast<double>(pos[j].x) - static_cast<double>(pi.x);
                        double dy = static_cast<double>(pos[j].y) - static_cast<double>(pi.y);
                        if (wrap) {
                            dx = wrap_delta(dx, width_d);
                            dy = wrap_delta(dy, height_d);
                        }
                        double dist = std::sqrt(dx * dx + dy * dy);
                        if (dist < 0.0001) {
                            const double ang = static_cast<double>((static_cast<int64_t>(ids[i]) * 7 + static_cast<int64_t>(ids[j]) * 13) % 628) * 0.01;
                            dx = std::cos(ang);
                            dy = std::sin(ang);
                            dist = 0.0001;
                        }
                        const double reach = static_cast<double>(radii[i]) + static_cast<double>(radii[j]);
                        if (dist <= reach * static_cast<double>(agg_link_factor)) {
                            contacts.push_back(i);
                            contacts.push_back(j);
                        }
                        if (fs == 0.0 || dist >= er) {
                            continue;
                        }
                        const int ki = kinds[i];
                        const int kj = kinds[j];
                        const double r_eq = static_cast<double>(kind_radius[ki]) + static_cast<double>(kind_radius[kj]);
                        const double soft = soften * r_eq;
                        const double sigma = std::sqrt(r_eq * r_eq + soft * soft) * inv_root;
                        double r_eff = std::sqrt(dist * dist + soft * soft);
                        if (r_eff < 0.0001) {
                            r_eff = 0.0001;
                        }
                        const double sr = sigma / r_eff;
                        const double s2 = sr * sr;
                        const double s6 = s2 * s2 * s2;
                        const double s12 = s6 * s6;
                        const double well = static_cast<double>(well_flat[ki * kind_count + kj]);
                        double force;
                        if (well <= 0.0) {
                            force = (24.0 * fs * sigma / r_eff) * (2.0 * s12);
                        } else {
                            const double eps = fs * well * sigma;
                            force = (24.0 * eps / r_eff) * (2.0 * s12 - s6);
                        }
                        if (dist > r_switch) {
                            double t = (dist - r_switch) / switch_denom;
                            t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
                            force *= 1.0 - t * t * (3.0 - 2.0 * t);
                        }
                        if ((ki == lipid_kind) != (kj == lipid_kind)) {
                            force *= static_cast<double>(lipid_other_scale);
                        }
                        if (force != 0.0) {
                            const double dirx = dx / dist;
                            const double diry = dy / dist;
                            const Vector2 a = accel[i];
                            const Vector2 b = accel[j];
                            const double fi = force / static_cast<double>(masses[i]);
                            const double fj = force / static_cast<double>(masses[j]);
                            accel[i] = Vector2(static_cast<float>(a.x - dirx * fi), static_cast<float>(a.y - diry * fi));
                            accel[j] = Vector2(static_cast<float>(b.x + dirx * fj), static_cast<float>(b.y + diry * fj));
                        }
                    }
                }
            }
        }
        Array out;
        out.push_back(accel);
        out.push_back(contacts);
        return out;
    }

    // v0.16: integrated complex-molecule uptake, digestion, waste excretion
    // and gut capacity cap. Mirrors _apply_complex_metabolism step by step.
    Array apply_complex_metabolism(
            int n,
            const PackedVector2Array &pos,
            const PackedInt32Array &kinds,
            const PackedFloat32Array &masses,
            const PackedInt32Array &agg_sizes,
            const PackedFloat64Array &energies_in,
            const PackedFloat32Array &capacities,
            const PackedFloat32Array &gut_in,
            const PackedFloat32Array &waste_in,
            const PackedFloat32Array &complex_parts_in,
            const PackedFloat32Array &complex_nutrient_in,
            const PackedFloat32Array &free_parts_in,
            const PackedFloat32Array &nutrient_in,
            const PackedFloat32Array &solid_in,
            float dt,
            int mc,
            int env_cols,
            int env_rows,
            float world_width,
            float world_height,
            float complex_max,
            float gut_cap_per_mass,
            float solitary_factor,
            int aggregate_min,
            float uptake_rate,
            const PackedFloat32Array &scales,
            float excrete_rate,
            float digest_rate,
            float energy_per_cell,
            float digest_yield) {
        PackedFloat32Array complex_parts = complex_parts_in;
        PackedFloat32Array complex_nutrient = complex_nutrient_in;
        PackedFloat32Array free_parts = free_parts_in;
        PackedFloat32Array nutrient = nutrient_in;
        PackedFloat32Array gut = gut_in;
        PackedFloat32Array waste = waste_in;
        PackedFloat64Array energies = energies_in;
        double uptake_total = 0.0;
        double excrete_total = 0.0;
        double digest_total = 0.0;
        const double cell_w = static_cast<double>(world_width) / static_cast<double>(env_cols);
        const double cell_h = static_cast<double>(world_height) / static_cast<double>(env_rows);
        const int kind_count = static_cast<int>(scales.size() / 3);
        for (int i = 0; i < n; ++i) {
            const int kind = kinds[i];
            const int col = std::min(std::max(static_cast<int>(std::floor(static_cast<double>(pos[i].x) / cell_w)), 0), env_cols - 1);
            const int row = std::min(std::max(static_cast<int>(std::floor(static_cast<double>(pos[i].y) / cell_h)), 0), env_rows - 1);
            const int cell = row * env_cols + col;
            const int base = cell * mc;
            const int ub = i * mc;
            const double agg_factor = agg_sizes[i] >= aggregate_min ? 1.0 : static_cast<double>(solitary_factor);
            const double mass_eff = std::fmax(0.2, static_cast<double>(masses[i]));
            const double gut_cap = static_cast<double>(gut_cap_per_mass) * mass_eff * agg_factor;
            const int ki = kind >= 0 && kind < kind_count ? kind : 0;
            const double uptake_scale = scales[ki];
            const double excrete_scale = scales[kind_count + ki];
            const double digest_scale = scales[kind_count * 2 + ki];
            double gut_sum = 0.0;
            for (int k = 0; k < mc; ++k) {
                gut_sum += gut[ub + k];
            }
            const double q_complex = complex_nutrient[cell];
            if (q_complex > 0.000001) {
                const double room = std::fmax(0.0, gut_cap - gut_sum);
                if (room > 0.000001) {
                    const double solid = cell < solid_in.size() ? static_cast<double>(solid_in[cell]) : 0.0;
                    const double want = static_cast<double>(uptake_rate) * agg_factor * uptake_scale * mass_eff * dt * (1.0 - solid);
                    const double take = std::fmin(std::fmin(room, q_complex), want);
                    if (take > 0.0000001) {
                        const double frac = take / q_complex;
                        double remaining = 0.0;
                        for (int k = 0; k < mc; ++k) {
                            const double part_take = static_cast<double>(complex_parts[base + k]) * frac;
                            complex_parts[base + k] = static_cast<float>(std::fmax(0.0, static_cast<double>(complex_parts[base + k]) - part_take));
                            gut[ub + k] = static_cast<float>(static_cast<double>(gut[ub + k]) + part_take);
                            remaining += static_cast<double>(complex_parts[base + k]);
                        }
                        complex_nutrient[cell] = static_cast<float>(std::fmin(std::fmax(remaining, 0.0), static_cast<double>(complex_max)));
                        gut_sum += take;
                        uptake_total += take;
                    }
                }
            }
            double ere = static_cast<double>(excrete_rate) * agg_factor * excrete_scale * dt;
            ere = std::fmin(1.0, ere);
            if (ere > 0.0) {
                double q_free = nutrient[cell];
                for (int k = 0; k < mc; ++k) {
                    const double amount = static_cast<double>(waste[ub + k]) * ere;
                    if (amount <= 0.0) {
                        continue;
                    }
                    const double room_free = std::fmax(0.0, 1.0 - q_free);
                    const double take_free = std::fmin(amount, room_free);
                    if (take_free <= 0.0) {
                        continue;
                    }
                    waste[ub + k] = static_cast<float>(std::fmax(0.0, static_cast<double>(waste[ub + k]) - take_free));
                    free_parts[base + k] = static_cast<float>(std::fmin(std::fmax(static_cast<double>(free_parts[base + k]) + take_free, 0.0), 1.0));
                    q_free = std::fmin(std::fmax(q_free + take_free, 0.0), 1.0);
                    excrete_total += take_free;
                }
                nutrient[cell] = static_cast<float>(q_free);
            }
            double dr = static_cast<double>(digest_rate) * agg_factor * digest_scale * dt;
            dr = std::fmin(1.0, dr);
            double gain = 0.0;
            if (dr > 0.0) {
                for (int k = 0; k < mc; ++k) {
                    const double amount = static_cast<double>(gut[ub + k]) * dr;
                    if (amount <= 0.0) {
                        continue;
                    }
                    gut[ub + k] = static_cast<float>(std::fmax(0.0, static_cast<double>(gut[ub + k]) - amount));
                    digest_total += amount;
                    if (k == kind) {
                        gain += amount * static_cast<double>(energy_per_cell) * static_cast<double>(digest_yield);
                    } else {
                        waste[ub + k] = static_cast<float>(static_cast<double>(waste[ub + k]) + amount);
                    }
                }
            }
            if (gain > 0.0) {
                energies[i] = std::fmin(std::fmax(energies[i] + gain, 0.0), static_cast<double>(capacities[i]));
            }
            double gut_after = 0.0;
            for (int k = 0; k < mc; ++k) {
                gut_after += gut[ub + k];
            }
            if (gut_after > gut_cap + 0.000001 && gut_after > 0.0) {
                const double keep_scale = gut_cap / gut_after;
                for (int k = 0; k < mc; ++k) {
                    const double kept = static_cast<double>(gut[ub + k]) * keep_scale;
                    waste[ub + k] = static_cast<float>(static_cast<double>(waste[ub + k]) + (static_cast<double>(gut[ub + k]) - kept));
                    gut[ub + k] = static_cast<float>(kept);
                }
            }
        }
        Array out;
        out.push_back(complex_parts);
        out.push_back(complex_nutrient);
        out.push_back(free_parts);
        out.push_back(nutrient);
        out.push_back(gut);
        out.push_back(waste);
        out.push_back(energies);
        out.push_back(uptake_total);
        out.push_back(excrete_total);
        out.push_back(digest_total);
        return out;
    }

    // v0.16: recompute solid fraction, free volume, density, pressure and
    // pressure gradient from unit positions and medium mass.
    Array compute_medium_fields(
            int n,
            const PackedVector2Array &pos,
            const PackedFloat32Array &radii,
            const PackedFloat32Array &medium_mass,
            const PackedByteArray &membrane_inside,
            int membrane_cell_count,
            int cols,
            int rows,
            float width,
            float height,
            bool wrap,
            float medium_stiffness,
            float rest_density,
            float max_solid_fraction) {
        const int total = cols * rows;
        PackedFloat32Array solid;
        PackedFloat32Array free_volume;
        PackedFloat32Array density;
        PackedFloat32Array pressure;
        PackedVector2Array pressure_accel;
        solid.resize(total);
        free_volume.resize(total);
        density.resize(total);
        pressure.resize(total);
        pressure_accel.resize(total);
        for (int i = 0; i < total; ++i) {
            solid[i] = 0.0f;
        }
        const double cell_w = static_cast<double>(width) / static_cast<double>(cols);
        const double cell_h = static_cast<double>(height) / static_cast<double>(rows);
        const double cell_area = cell_w * cell_h;
        for (int i = 0; i < n; ++i) {
            const double px = static_cast<double>(pos[i].x);
            const double py = static_cast<double>(pos[i].y);
            const int col = std::min(std::max(static_cast<int>(std::floor(px / cell_w)), 0), cols - 1);
            const int row = std::min(std::max(static_cast<int>(std::floor(py / cell_h)), 0), rows - 1);
            const int idx = row * cols + col;
            const double r = static_cast<double>(radii[i]);
            solid[idx] = static_cast<float>(static_cast<double>(solid[idx]) + 3.14159265358979323846 * r * r / cell_area);
        }
        for (int i = 0; i < total; ++i) {
            solid[i] = static_cast<float>(std::fmin(std::fmax(static_cast<double>(solid[i]), 0.0), static_cast<double>(max_solid_fraction)));
            const double fv = cell_area * (1.0 - static_cast<double>(solid[i]));
            free_volume[i] = static_cast<float>(fv);
            const double rho = static_cast<double>(medium_mass[i]) / std::fmax(fv, cell_area * 0.0001);
            density[i] = static_cast<float>(rho);
            pressure[i] = static_cast<float>(static_cast<double>(medium_stiffness) * (rho / static_cast<double>(rest_density) - 1.0));
        }
        if (medium_stiffness <= 0.0) {
            for (int i = 0; i < total; ++i) {
                pressure_accel[i] = Vector2(0.0, 0.0);
            }
            Array out;
            out.push_back(solid);
            out.push_back(free_volume);
            out.push_back(density);
            out.push_back(pressure);
            out.push_back(pressure_accel);
            return out;
        }
        const double two_w = 2.0 * cell_w;
        const double two_h = 2.0 * cell_h;
        const bool has_mask = membrane_inside.size() == total;
        if (membrane_cell_count <= 0) {
            if (!wrap) {
                for (int row = 0; row < rows; ++row) {
                    const int row_base = row * cols;
                    for (int col = 0; col < cols; ++col) {
                        const int idx = row_base + col;
                        double gx = 0.0;
                        if (col == 0) {
                            gx = (static_cast<double>(pressure[idx + 1]) - static_cast<double>(pressure[idx])) / cell_w;
                        } else if (col == cols - 1) {
                            gx = (static_cast<double>(pressure[idx]) - static_cast<double>(pressure[idx - 1])) / cell_w;
                        } else {
                            gx = (static_cast<double>(pressure[idx + 1]) - static_cast<double>(pressure[idx - 1])) / two_w;
                        }
                        double gy = 0.0;
                        if (row == 0) {
                            gy = (static_cast<double>(pressure[idx + cols]) - static_cast<double>(pressure[idx])) / cell_h;
                        } else if (row == rows - 1) {
                            gy = (static_cast<double>(pressure[idx]) - static_cast<double>(pressure[idx - cols])) / cell_h;
                        } else {
                            gy = (static_cast<double>(pressure[idx + cols]) - static_cast<double>(pressure[idx - cols])) / two_h;
                        }
                        const double rho = std::fmax(static_cast<double>(density[idx]), 0.1);
                        pressure_accel[idx] = Vector2(static_cast<float>(-gx / rho), static_cast<float>(-gy / rho));
                    }
                }
            } else {
                for (int row = 0; row < rows; ++row) {
                    for (int col = 0; col < cols; ++col) {
                        const int idx = row * cols + col;
                        const int lc = ((col - 1) % cols + cols) % cols;
                        const int rc = ((col + 1) % cols + cols) % cols;
                        const int tr = ((row - 1) % rows + rows) % rows;
                        const int br = ((row + 1) % rows + rows) % rows;
                        const double gx = (static_cast<double>(pressure[row * cols + rc]) - static_cast<double>(pressure[row * cols + lc])) / two_w;
                        const double gy = (static_cast<double>(pressure[br * cols + col]) - static_cast<double>(pressure[tr * cols + col])) / two_h;
                        const double rho = std::fmax(static_cast<double>(density[idx]), 0.1);
                        pressure_accel[idx] = Vector2(static_cast<float>(-gx / rho), static_cast<float>(-gy / rho));
                    }
                }
            }
        } else {
            for (int row = 0; row < rows; ++row) {
                for (int col = 0; col < cols; ++col) {
                    const int idx = row * cols + col;
                    const unsigned char side = has_mask ? membrane_inside[idx] : 0;
                    bool left_ok = wrap || col > 0;
                    bool right_ok = wrap || col < cols - 1;
                    bool up_ok = wrap || row > 0;
                    bool down_ok = wrap || row < rows - 1;
                    const int li = row * cols + (((col - 1) % cols + cols) % cols);
                    const int ri = row * cols + (((col + 1) % cols + cols) % cols);
                    const int ti = (((row - 1) % rows + rows) % rows) * cols + col;
                    const int bi = (((row + 1) % rows + rows) % rows) * cols + col;
                    if (has_mask) {
                        if (left_ok && membrane_inside[li] != side) left_ok = false;
                        if (right_ok && membrane_inside[ri] != side) right_ok = false;
                        if (up_ok && membrane_inside[ti] != side) up_ok = false;
                        if (down_ok && membrane_inside[bi] != side) down_ok = false;
                    }
                    double gx = 0.0;
                    if (left_ok && right_ok) {
                        gx = (static_cast<double>(pressure[ri]) - static_cast<double>(pressure[li])) / two_w;
                    } else if (right_ok) {
                        gx = (static_cast<double>(pressure[ri]) - static_cast<double>(pressure[idx])) / cell_w;
                    } else if (left_ok) {
                        gx = (static_cast<double>(pressure[idx]) - static_cast<double>(pressure[li])) / cell_w;
                    }
                    double gy = 0.0;
                    if (up_ok && down_ok) {
                        gy = (static_cast<double>(pressure[bi]) - static_cast<double>(pressure[ti])) / two_h;
                    } else if (down_ok) {
                        gy = (static_cast<double>(pressure[bi]) - static_cast<double>(pressure[idx])) / cell_h;
                    } else if (up_ok) {
                        gy = (static_cast<double>(pressure[idx]) - static_cast<double>(pressure[ti])) / cell_h;
                    }
                    const double rho = std::fmax(static_cast<double>(density[idx]), 0.1);
                    pressure_accel[idx] = Vector2(static_cast<float>(-gx / rho), static_cast<float>(-gy / rho));
                }
            }
        }
        Array out;
        out.push_back(solid);
        out.push_back(free_volume);
        out.push_back(density);
        out.push_back(pressure);
        out.push_back(pressure_accel);
        return out;
    }

    // v0.16: evolve the medium velocity and mass fields (mirrors _evolve_medium).
    Array evolve_medium(
            float dt,
            const PackedVector2Array &medium_velocity,
            const PackedFloat32Array &medium_mass,
            const PackedVector2Array &pressure_accel,
            const PackedByteArray &membrane_inside,
            int membrane_cell_count,
            int cols,
            int rows,
            float width,
            float height,
            bool wrap,
            float viscosity,
            float flow_damping,
            float max_speed) {
        const int total = cols * rows;
        const double cell_w = static_cast<double>(width) / static_cast<double>(cols);
        const double cell_h = static_cast<double>(height) / static_cast<double>(rows);
        const double damp = std::exp(-static_cast<double>(flow_damping) * dt);
        const double visc_coeff = std::fmin(1.0, static_cast<double>(viscosity) * dt);
        const double max_speed_d = max_speed;
        const bool has_mask = membrane_inside.size() == total;
        const bool mem = membrane_cell_count > 0 && has_mask;
        PackedVector2Array new_vel;
        new_vel.resize(total);
        auto idx_clamped = [&](int col, int row) {
            if (wrap) {
                col = ((col % cols) + cols) % cols;
                row = ((row % rows) + rows) % rows;
            } else {
                col = std::min(std::max(col, 0), cols - 1);
                row = std::min(std::max(row, 0), rows - 1);
            }
            return row * cols + col;
        };
        for (int row = 0; row < rows; ++row) {
            for (int col = 0; col < cols; ++col) {
                const int idx = row * cols + col;
                double vx = static_cast<double>(medium_velocity[idx].x) + static_cast<double>(pressure_accel[idx].x) * dt;
                double vy = static_cast<double>(medium_velocity[idx].y) + static_cast<double>(pressure_accel[idx].y) * dt;
                if (membrane_cell_count <= 0) {
                    const int li = idx_clamped(col - 1, row);
                    const int ri = idx_clamped(col + 1, row);
                    const int ti = idx_clamped(col, row - 1);
                    const int bi = idx_clamped(col, row + 1);
                    const double avx = (static_cast<double>(medium_velocity[li].x) + static_cast<double>(medium_velocity[ri].x) + static_cast<double>(medium_velocity[ti].x) + static_cast<double>(medium_velocity[bi].x)) * 0.25;
                    const double avy = (static_cast<double>(medium_velocity[li].y) + static_cast<double>(medium_velocity[ri].y) + static_cast<double>(medium_velocity[ti].y) + static_cast<double>(medium_velocity[bi].y)) * 0.25;
                    vx += (avx - vx) * visc_coeff;
                    vy += (avy - vy) * visc_coeff;
                } else if (mem) {
                    const unsigned char side = membrane_inside[idx];
                    double sumx = 0.0;
                    double sumy = 0.0;
                    int cnt = 0;
                    if (wrap || col > 0) {
                        const int li = row * cols + (((col - 1) % cols + cols) % cols);
                        if (membrane_inside[li] == side) {
                            sumx += static_cast<double>(medium_velocity[li].x);
                            sumy += static_cast<double>(medium_velocity[li].y);
                            cnt += 1;
                        }
                    }
                    if (wrap || col < cols - 1) {
                        const int ri = row * cols + (((col + 1) % cols + cols) % cols);
                        if (membrane_inside[ri] == side) {
                            sumx += static_cast<double>(medium_velocity[ri].x);
                            sumy += static_cast<double>(medium_velocity[ri].y);
                            cnt += 1;
                        }
                    }
                    if (wrap || row > 0) {
                        const int ti = (((row - 1) % rows + rows) % rows) * cols + col;
                        if (membrane_inside[ti] == side) {
                            sumx += static_cast<double>(medium_velocity[ti].x);
                            sumy += static_cast<double>(medium_velocity[ti].y);
                            cnt += 1;
                        }
                    }
                    if (wrap || row < rows - 1) {
                        const int bi = (((row + 1) % rows + rows) % rows) * cols + col;
                        if (membrane_inside[bi] == side) {
                            sumx += static_cast<double>(medium_velocity[bi].x);
                            sumy += static_cast<double>(medium_velocity[bi].y);
                            cnt += 1;
                        }
                    }
                    if (cnt > 0) {
                        const double avx = sumx / static_cast<double>(cnt);
                        const double avy = sumy / static_cast<double>(cnt);
                        vx += (avx - vx) * visc_coeff;
                        vy += (avy - vy) * visc_coeff;
                    }
                }
                vx *= damp;
                vy *= damp;
                const double speed_sq = vx * vx + vy * vy;
                if (speed_sq > max_speed_d * max_speed_d) {
                    const double inv = max_speed_d / std::sqrt(speed_sq);
                    vx *= inv;
                    vy *= inv;
                }
                new_vel[idx] = Vector2(static_cast<float>(vx), static_cast<float>(vy));
            }
        }
        const PackedFloat32Array old_mass = medium_mass;
        double total_before = 0.0;
        for (int i = 0; i < total; ++i) {
            total_before += static_cast<double>(old_mass[i]);
        }
        PackedFloat32Array new_mass;
        new_mass.resize(total);
        for (int row = 0; row < rows; ++row) {
            for (int col = 0; col < cols; ++col) {
                const int idx = row * cols + col;
                const double m = static_cast<double>(old_mass[idx]);
                const double vx = static_cast<double>(new_vel[idx].x);
                const double vy = static_cast<double>(new_vel[idx].y);
                double delta = 0.0;
                const unsigned char side = has_mask ? membrane_inside[idx] : 0;
                if (wrap || col > 0) {
                    const int li = row * cols + (((col - 1) % cols + cols) % cols);
                    if (!mem || membrane_inside[li] == side) {
                        const double ul = 0.5 * (vx + static_cast<double>(new_vel[li].x));
                        if (ul > 0.0) {
                            delta += ul * static_cast<double>(old_mass[li]) * dt / cell_w;
                        } else {
                            delta += ul * m * dt / cell_w;
                        }
                    }
                }
                if (wrap || col < cols - 1) {
                    const int ri = row * cols + (((col + 1) % cols + cols) % cols);
                    if (!mem || membrane_inside[ri] == side) {
                        const double ur = 0.5 * (vx + static_cast<double>(new_vel[ri].x));
                        if (ur > 0.0) {
                            delta -= ur * m * dt / cell_w;
                        } else {
                            delta -= ur * static_cast<double>(old_mass[ri]) * dt / cell_w;
                        }
                    }
                }
                if (wrap || row > 0) {
                    const int ti = (((row - 1) % rows + rows) % rows) * cols + col;
                    if (!mem || membrane_inside[ti] == side) {
                        const double ut = 0.5 * (vy + static_cast<double>(new_vel[ti].y));
                        if (ut > 0.0) {
                            delta += ut * static_cast<double>(old_mass[ti]) * dt / cell_h;
                        } else {
                            delta += ut * m * dt / cell_h;
                        }
                    }
                }
                if (wrap || row < rows - 1) {
                    const int bi = (((row + 1) % rows + rows) % rows) * cols + col;
                    if (!mem || membrane_inside[bi] == side) {
                        const double ub = 0.5 * (vy + static_cast<double>(new_vel[bi].y));
                        if (ub > 0.0) {
                            delta -= ub * m * dt / cell_h;
                        } else {
                            delta -= ub * static_cast<double>(old_mass[bi]) * dt / cell_h;
                        }
                    }
                }
                new_mass[idx] = static_cast<float>(std::fmax(0.0, m + delta));
            }
        }
        double total_after = 0.0;
        int heaviest = 0;
        for (int i = 0; i < total; ++i) {
            total_after += static_cast<double>(new_mass[i]);
            if (new_mass[i] > new_mass[heaviest]) {
                heaviest = i;
            }
        }
        if (total_after > 0.000001 && total_before > 0.0) {
            new_mass[heaviest] = static_cast<float>(std::fmax(0.0, static_cast<double>(new_mass[heaviest]) + total_before - total_after));
        }
        Array out;
        out.push_back(new_vel);
        out.push_back(new_mass);
        return out;
    }

    // v0.16: upwind advection + explicit diffusion of free/complex nutrients.
    Array evolve_nutrients(
            float dt,
            const PackedFloat32Array &free_in,
            const PackedFloat32Array &complex_in,
            const PackedVector2Array &medium_velocity,
            const PackedByteArray &membrane_inside,
            int membrane_cell_count,
            bool has_flow,
            bool has_complex,
            float nutrient_diffusion,
            float membrane_permeability,
            int cols,
            int rows,
            float width,
            float height,
            bool wrap,
            int mc,
            float complex_max) {
        const int total_cells = cols * rows;
        const double fw = static_cast<double>(dt) * static_cast<double>(cols) / static_cast<double>(width);
        const double fh = static_cast<double>(dt) * static_cast<double>(rows) / static_cast<double>(height);
        PackedFloat32Array out_free;
        PackedFloat32Array out_complex;
        out_free.resize(total_cells * mc);
        out_complex.resize(has_complex ? total_cells * mc : 0);
        const bool mem = membrane_cell_count > 0 && membrane_inside.size() == total_cells;
        auto wrap_or_clamp = [&](int col, int row) {
            if (wrap) {
                col = ((col % cols) + cols) % cols;
                row = ((row % rows) + rows) % rows;
            } else {
                col = std::min(std::max(col, 0), cols - 1);
                row = std::min(std::max(row, 0), rows - 1);
            }
            return row * cols + col;
        };
        if (has_flow) {
            for (int row = 0; row < rows; ++row) {
                for (int col = 0; col < cols; ++col) {
                    const int idx = row * cols + col;
                    const int base = idx * mc;
                    const double vx = static_cast<double>(medium_velocity[idx].x);
                    const double vy = static_cast<double>(medium_velocity[idx].y);
                    const int li = row * cols + (((col - 1) % cols + cols) % cols);
                    const int ri = row * cols + (((col + 1) % cols + cols) % cols);
                    const int ti = (((row - 1) % rows + rows) % rows) * cols + col;
                    const int bi = (((row + 1) % rows + rows) % rows) * cols + col;
                    const int lb = li * mc;
                    const int rb = ri * mc;
                    const int tb = ti * mc;
                    const int bb = bi * mc;
                    const double ul = 0.5 * (vx + static_cast<double>(medium_velocity[li].x));
                    const double ur = 0.5 * (vx + static_cast<double>(medium_velocity[ri].x));
                    const double ut = 0.5 * (vy + static_cast<double>(medium_velocity[ti].y));
                    const double ub = 0.5 * (vy + static_cast<double>(medium_velocity[bi].y));
                    const unsigned char side = mem ? membrane_inside[idx] : 0;
                    const double cl_s = (wrap || col > 0) && (!mem || membrane_inside[li] == side) ? ul * fw : 0.0;
                    const double cr_s = (wrap || col < cols - 1) && (!mem || membrane_inside[ri] == side) ? -ur * fw : 0.0;
                    const double ct_s = (wrap || row > 0) && (!mem || membrane_inside[ti] == side) ? ut * fh : 0.0;
                    const double cb_s = (wrap || row < rows - 1) && (!mem || membrane_inside[bi] == side) ? -ub * fh : 0.0;
                    const int l_src = ul > 0.0 ? lb : base;
                    const int r_src = ur > 0.0 ? base : rb;
                    const int t_src = ut > 0.0 ? tb : base;
                    const int b_src = ub > 0.0 ? base : bb;
                    for (int k = 0; k < mc; ++k) {
                        const double v = static_cast<double>(free_in[base + k]) + cl_s * static_cast<double>(free_in[l_src + k]) + cr_s * static_cast<double>(free_in[r_src + k]) + ct_s * static_cast<double>(free_in[t_src + k]) + cb_s * static_cast<double>(free_in[b_src + k]);
                        out_free[base + k] = static_cast<float>(std::fmin(std::fmax(v, 0.0), 1.0));
                    }
                    if (has_complex) {
                        for (int k = 0; k < mc; ++k) {
                            const double v = static_cast<double>(complex_in[base + k]) + cl_s * static_cast<double>(complex_in[l_src + k]) + cr_s * static_cast<double>(complex_in[r_src + k]) + ct_s * static_cast<double>(complex_in[t_src + k]) + cb_s * static_cast<double>(complex_in[b_src + k]);
                            out_complex[base + k] = static_cast<float>(std::fmin(std::fmax(v, 0.0), static_cast<double>(complex_max)));
                        }
                    }
                }
            }
        } else {
            out_free = free_in;
            if (has_complex) {
                out_complex = complex_in;
            }
        }
        if (nutrient_diffusion > 0.0) {
            const double coeff = std::fmin(1.0, static_cast<double>(nutrient_diffusion) * dt);
            const double spread = coeff * 0.25;
            const PackedFloat32Array adv_free = out_free;
            const PackedFloat32Array adv_complex = has_complex ? out_complex : PackedFloat32Array();
            if (!mem) {
                const double keep = 1.0 - coeff;
                for (int row = 0; row < rows; ++row) {
                    for (int col = 0; col < cols; ++col) {
                        const int idx = row * cols + col;
                        const int base = idx * mc;
                        const int lb = wrap_or_clamp(col - 1, row) * mc;
                        const int rb = wrap_or_clamp(col + 1, row) * mc;
                        const int tb = wrap_or_clamp(col, row - 1) * mc;
                        const int bb = wrap_or_clamp(col, row + 1) * mc;
                        for (int k = 0; k < mc; ++k) {
                            const double v = keep * static_cast<double>(adv_free[base + k]) + spread * (static_cast<double>(adv_free[lb + k]) + static_cast<double>(adv_free[rb + k]) + static_cast<double>(adv_free[tb + k]) + static_cast<double>(adv_free[bb + k]));
                            out_free[base + k] = static_cast<float>(std::fmin(std::fmax(v, 0.0), 1.0));
                        }
                        if (has_complex) {
                            for (int k = 0; k < mc; ++k) {
                                const double v = keep * static_cast<double>(adv_complex[base + k]) + spread * (static_cast<double>(adv_complex[lb + k]) + static_cast<double>(adv_complex[rb + k]) + static_cast<double>(adv_complex[tb + k]) + static_cast<double>(adv_complex[bb + k]));
                                out_complex[base + k] = static_cast<float>(std::fmin(std::fmax(v, 0.0), static_cast<double>(complex_max)));
                            }
                        }
                    }
                }
            } else {
                const double perm = membrane_permeability;
                for (int row = 0; row < rows; ++row) {
                    for (int col = 0; col < cols; ++col) {
                        const int idx = row * cols + col;
                        const int base = idx * mc;
                        const int li = wrap_or_clamp(col - 1, row);
                        const int ri = wrap_or_clamp(col + 1, row);
                        const int ti = wrap_or_clamp(col, row - 1);
                        const int bi = wrap_or_clamp(col, row + 1);
                        const unsigned char side = membrane_inside[idx];
                        const double pl = membrane_inside[li] == side ? 1.0 : perm;
                        const double pr = membrane_inside[ri] == side ? 1.0 : perm;
                        const double pt = membrane_inside[ti] == side ? 1.0 : perm;
                        const double pb = membrane_inside[bi] == side ? 1.0 : perm;
                        const int lb = li * mc;
                        const int rb = ri * mc;
                        const int tb = ti * mc;
                        const int bb = bi * mc;
                        for (int k = 0; k < mc; ++k) {
                            const double f = static_cast<double>(adv_free[base + k]);
                            const double v = f + spread * (pl * (static_cast<double>(adv_free[lb + k]) - f) + pr * (static_cast<double>(adv_free[rb + k]) - f) + pt * (static_cast<double>(adv_free[tb + k]) - f) + pb * (static_cast<double>(adv_free[bb + k]) - f));
                            out_free[base + k] = static_cast<float>(std::fmin(std::fmax(v, 0.0), 1.0));
                        }
                        if (has_complex) {
                            for (int k = 0; k < mc; ++k) {
                                const double fc = static_cast<double>(adv_complex[base + k]);
                                const double v = fc + spread * (pl * (static_cast<double>(adv_complex[lb + k]) - fc) + pr * (static_cast<double>(adv_complex[rb + k]) - fc) + pt * (static_cast<double>(adv_complex[tb + k]) - fc) + pb * (static_cast<double>(adv_complex[bb + k]) - fc));
                                out_complex[base + k] = static_cast<float>(std::fmin(std::fmax(v, 0.0), static_cast<double>(complex_max)));
                            }
                        }
                    }
                }
            }
        }
        Array out;
        out.push_back(out_free);
        out.push_back(out_complex);
        return out;
    }

    // v0.16: signal advection/diffusion/decay (mirrors _evolve_signal).
    PackedFloat32Array evolve_signal(
            float dt,
            const PackedFloat32Array &signal_in,
            const PackedVector2Array &medium_velocity,
            const PackedByteArray &membrane_inside,
            int membrane_cell_count,
            bool has_flow,
            bool wrap,
            int cols,
            int rows,
            float width,
            float height,
            float signal_diffusion,
            float signal_decay,
            float membrane_permeability,
            float max_signal) {
        const int total = cols * rows;
        if (signal_in.size() != total) {
            return signal_in;
        }
        PackedFloat32Array out;
        const bool mem = membrane_cell_count > 0 && membrane_inside.size() == total;
        auto idx_or_self = [&](int col, int row) {
            if (wrap) {
                col = ((col % cols) + cols) % cols;
                row = ((row % rows) + rows) % rows;
            } else {
                col = std::min(std::max(col, 0), cols - 1);
                row = std::min(std::max(row, 0), rows - 1);
            }
            return row * cols + col;
        };
        auto in_bounds = [&](int col, int row) {
            return wrap || (col >= 0 && col < cols && row >= 0 && row < rows);
        };
        auto wrapped_idx = [&](int col, int row) {
            col = ((col % cols) + cols) % cols;
            row = ((row % rows) + rows) % rows;
            return row * cols + col;
        };
        bool coupled_done = false;
        if (has_flow) {
            out.resize(total);
            const double fw = static_cast<double>(dt) * static_cast<double>(cols) / static_cast<double>(width);
            const double fh = static_cast<double>(dt) * static_cast<double>(rows) / static_cast<double>(height);
            const bool coupled = signal_diffusion > 0.0;
            const double coeff = coupled ? std::fmin(1.0, static_cast<double>(signal_diffusion) * dt) : 0.0;
            const double spread = coeff * 0.25;
            const double coupled_decay = signal_decay > 0.0 ? std::exp(-static_cast<double>(signal_decay) * dt) : 1.0;
            const double perm = membrane_permeability;
            if (coupled && !mem && !wrap) {
                for (int row = 0; row < rows; ++row) {
                    const int base = row * cols;
                    for (int col = 0; col < cols; ++col) {
                        const int idx = base + col;
                        const double vx = static_cast<double>(medium_velocity[idx].x);
                        const double vy = static_cast<double>(medium_velocity[idx].y);
                        const double f = static_cast<double>(signal_in[idx]);
                        double value = f;
                        if (vx > 0.0) {
                            if (col > 0) value += vx * fw * (static_cast<double>(signal_in[idx - 1]) - f);
                        } else if (vx < 0.0) {
                            if (col < cols - 1) value += (-vx) * fw * (static_cast<double>(signal_in[idx + 1]) - f);
                        }
                        if (vy > 0.0) {
                            if (row > 0) value += vy * fh * (static_cast<double>(signal_in[idx - cols]) - f);
                        } else if (vy < 0.0) {
                            if (row < rows - 1) value += (-vy) * fh * (static_cast<double>(signal_in[idx + cols]) - f);
                        }
                        const int lb = col > 0 ? idx - 1 : idx;
                        const int rb = col < cols - 1 ? idx + 1 : idx;
                        const int tb = row > 0 ? idx - cols : idx;
                        const int bb = row < rows - 1 ? idx + cols : idx;
                        value += spread * (static_cast<double>(signal_in[lb]) + static_cast<double>(signal_in[rb]) + static_cast<double>(signal_in[tb]) + static_cast<double>(signal_in[bb]) - 4.0 * f);
                        value *= coupled_decay;
                        out[idx] = static_cast<float>(std::fmin(std::fmax(value, 0.0), static_cast<double>(max_signal)));
                    }
                }
                coupled_done = true;
            } else {
                for (int row = 0; row < rows; ++row) {
                    for (int col = 0; col < cols; ++col) {
                        const int idx = row * cols + col;
                        const double vx = static_cast<double>(medium_velocity[idx].x);
                        const double vy = static_cast<double>(medium_velocity[idx].y);
                        const double f = static_cast<double>(signal_in[idx]);
                        const unsigned char side = mem ? membrane_inside[idx] : 0;
                        double value = f;
                        if (vx > 0.0) {
                            if (in_bounds(col - 1, row)) {
                                const int li = wrapped_idx(col - 1, row);
                                if (!mem || membrane_inside[li] == side) value += vx * fw * (static_cast<double>(signal_in[li]) - f);
                            }
                        } else if (vx < 0.0) {
                            if (in_bounds(col + 1, row)) {
                                const int ri = wrapped_idx(col + 1, row);
                                if (!mem || membrane_inside[ri] == side) value += (-vx) * fw * (static_cast<double>(signal_in[ri]) - f);
                            }
                        }
                        if (vy > 0.0) {
                            if (in_bounds(col, row - 1)) {
                                const int ti = wrapped_idx(col, row - 1);
                                if (!mem || membrane_inside[ti] == side) value += vy * fh * (static_cast<double>(signal_in[ti]) - f);
                            }
                        } else if (vy < 0.0) {
                            if (in_bounds(col, row + 1)) {
                                const int bi = wrapped_idx(col, row + 1);
                                if (!mem || membrane_inside[bi] == side) value += (-vy) * fh * (static_cast<double>(signal_in[bi]) - f);
                            }
                        }
                        if (coupled) {
                            const int lb = idx_or_self(col - 1, row);
                            const int rb = idx_or_self(col + 1, row);
                            const int tb = idx_or_self(col, row - 1);
                            const int bb = idx_or_self(col, row + 1);
                            const double pl = (!mem || membrane_inside[lb] == side) ? 1.0 : perm;
                            const double pr = (!mem || membrane_inside[rb] == side) ? 1.0 : perm;
                            const double pt = (!mem || membrane_inside[tb] == side) ? 1.0 : perm;
                            const double pb = (!mem || membrane_inside[bb] == side) ? 1.0 : perm;
                            value += spread * (pl * (static_cast<double>(signal_in[lb]) - f) + pr * (static_cast<double>(signal_in[rb]) - f) + pt * (static_cast<double>(signal_in[tb]) - f) + pb * (static_cast<double>(signal_in[bb]) - f));
                            value *= coupled_decay;
                        }
                        out[idx] = static_cast<float>(std::fmin(std::fmax(value, 0.0), static_cast<double>(max_signal)));
                    }
                }
                if (coupled) {
                    coupled_done = true;
                }
            }
        } else {
            out = signal_in;
        }
        const bool decay_on = signal_decay > 0.0;
        const double decay_factor = decay_on ? std::exp(-static_cast<double>(signal_decay) * dt) : 1.0;
        if (coupled_done) {
            return out;
        }
        if (signal_diffusion > 0.0) {
            const double coeff = std::fmin(1.0, static_cast<double>(signal_diffusion) * dt);
            const double spread = coeff * 0.25;
            PackedFloat32Array next;
            next.resize(total);
            if (membrane_cell_count <= 0) {
                const double keep = 1.0 - coeff;
                for (int row = 0; row < rows; ++row) {
                    for (int col = 0; col < cols; ++col) {
                        const int idx = row * cols + col;
                        const int lb = idx_or_self(col - 1, row);
                        const int rb = idx_or_self(col + 1, row);
                        const int tb = idx_or_self(col, row - 1);
                        const int bb = idx_or_self(col, row + 1);
                        double value = keep * static_cast<double>(out[idx]) + spread * (static_cast<double>(out[lb]) + static_cast<double>(out[rb]) + static_cast<double>(out[tb]) + static_cast<double>(out[bb]));
                        if (decay_on) value *= decay_factor;
                        next[idx] = static_cast<float>(std::fmin(std::fmax(value, 0.0), static_cast<double>(max_signal)));
                    }
                }
            } else if (mem) {
                const double perm = membrane_permeability;
                for (int row = 0; row < rows; ++row) {
                    for (int col = 0; col < cols; ++col) {
                        const int idx = row * cols + col;
                        const int li = idx_or_self(col - 1, row);
                        const int ri = idx_or_self(col + 1, row);
                        const int ti = idx_or_self(col, row - 1);
                        const int bi = idx_or_self(col, row + 1);
                        const unsigned char side = membrane_inside[idx];
                        const double pl = membrane_inside[li] == side ? 1.0 : perm;
                        const double pr = membrane_inside[ri] == side ? 1.0 : perm;
                        const double pt = membrane_inside[ti] == side ? 1.0 : perm;
                        const double pb = membrane_inside[bi] == side ? 1.0 : perm;
                        const double f = static_cast<double>(out[idx]);
                        double value = f + spread * (pl * (static_cast<double>(out[li]) - f) + pr * (static_cast<double>(out[ri]) - f) + pt * (static_cast<double>(out[ti]) - f) + pb * (static_cast<double>(out[bi]) - f));
                        if (decay_on) value *= decay_factor;
                        next[idx] = static_cast<float>(std::fmin(std::fmax(value, 0.0), static_cast<double>(max_signal)));
                    }
                }
            } else {
                for (int i = 0; i < total; ++i) next[i] = out[i];
            }
            out = next;
        } else if (decay_on) {
            for (int i = 0; i < total; ++i) {
                out[i] = static_cast<float>(std::fmin(std::fmax(static_cast<double>(out[i]) * decay_factor, 0.0), static_cast<double>(max_signal)));
            }
        }
        return out;
    }
};

void ProtoNative::_bind_methods() {
    ClassDB::bind_method(D_METHOD("compute_pair_forces",
            "n", "pos", "radii", "masses", "kinds", "ids", "range_sq", "cols", "rows",
            "width", "height", "wrap", "force_strength", "effect_range", "lj_softening",
            "lj_switch_fraction", "well_flat", "kind_radius", "kind_count", "agg_link_factor",
            "lipid_kind", "lipid_other_scale"),
            &ProtoNative::compute_pair_forces);
    ClassDB::bind_method(D_METHOD("apply_complex_metabolism",
            "n", "pos", "kinds", "masses", "agg_sizes", "energies", "capacities", "gut", "waste",
            "complex_parts", "complex_nutrient", "free_parts", "nutrient", "solid_fraction", "dt",
            "molecule_count", "env_cols", "env_rows", "world_width", "world_height", "complex_max",
            "gut_cap_per_mass", "solitary_factor", "aggregate_min", "uptake_rate", "scales",
            "excrete_rate", "digest_rate", "energy_per_cell", "digest_yield"),
            &ProtoNative::apply_complex_metabolism);
    ClassDB::bind_method(D_METHOD("compute_medium_fields",
            "n", "pos", "radii", "medium_mass", "membrane_inside", "membrane_cell_count",
            "cols", "rows", "width", "height", "wrap", "medium_stiffness", "rest_density",
            "max_solid_fraction"),
            &ProtoNative::compute_medium_fields);
    ClassDB::bind_method(D_METHOD("evolve_medium",
            "dt", "medium_velocity", "medium_mass", "pressure_accel", "membrane_inside",
            "membrane_cell_count", "cols", "rows", "width", "height", "wrap", "viscosity",
            "flow_damping", "max_speed"),
            &ProtoNative::evolve_medium);
    ClassDB::bind_method(D_METHOD("evolve_nutrients",
            "dt", "free_parts", "complex_parts", "medium_velocity", "membrane_inside",
            "membrane_cell_count", "has_flow", "has_complex", "nutrient_diffusion",
            "membrane_permeability", "cols", "rows", "width", "height", "wrap",
            "molecule_count", "complex_max"),
            &ProtoNative::evolve_nutrients);
    ClassDB::bind_method(D_METHOD("evolve_signal",
            "dt", "signal", "medium_velocity", "membrane_inside", "membrane_cell_count",
            "has_flow", "wrap", "cols", "rows", "width", "height", "signal_diffusion",
            "signal_decay", "membrane_permeability", "max_signal"),
            &ProtoNative::evolve_signal);
}

void initialize_proto_native_module(ModuleInitializationLevel p_level) {
    if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
        return;
    }
    ClassDB::register_class<ProtoNative>();
}

void uninitialize_proto_native_module(ModuleInitializationLevel p_level) {
    (void)p_level;
}

extern "C" {
GDExtensionBool GDE_EXPORT proto_native_library_init(
        GDExtensionInterfaceGetProcAddress p_get_proc_address,
        GDExtensionClassLibraryPtr p_library,
        GDExtensionInitialization *r_initialization) {
    godot::GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
    init_obj.register_initializer(initialize_proto_native_module);
    init_obj.register_terminator(uninitialize_proto_native_module);
    init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init_obj.init();
}
}
