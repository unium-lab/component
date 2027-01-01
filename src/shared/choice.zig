const std = @import("std");
const ui = @import("ui");

const Disabled = @import("disabled.zig").Disabled;
const Outcome = @import("then.zig").Outcome;

pub fn Option(
    comptime body: anytype,
    comptime chosen: anytype,
    comptime stray: []const u8,
) type {
    return struct {
        const Self = @This();

        pub const content = body;
        const picked = chosen;

        pub const view = @compileError(stray);

        pub fn value(_: Self, comptime to: anytype) Option(body, to, stray) {
            return .{};
        }
    };
}

fn Fixed(comptime given: anytype, Value: type) type {
    return struct {
        pub const Element: type = Value;

        pub const values: [given.len]Value = picked: {
            var result: [given.len]Value = undefined;
            for (&result, given) |*value, option| value.* = @TypeOf(option).picked;

            break :picked result;
        };

        pub fn all(_: anytype) []const Value {
            return &values;
        }

        pub fn valueOf(value: *const Value) Value {
            return value.*;
        }
    };
}

/// One option for each element of the slice that `source` returns. The value
/// of `option` is a function that tells the one of an element.
pub fn Listed(comptime source: anytype, comptime option: anytype) type {
    return struct {
        pub const Element: type = std.meta.Elem(ui.state.Returns(source));

        pub const content = @TypeOf(option).content;
        pub const all = source;
        const picked = @TypeOf(option).picked;

        pub fn valueOf(element: *const Element) ui.state.Returns(picked) {
            return picked(element);
        }
    };
}

/// `given` is a tuple of options or a `Listed`. `Self` answers with `indexAt`
/// which of the options lies at a place.
pub fn Choice(Self: type, comptime given: anytype, Target: type) type {
    return struct {
        pub const Options: type = if (@TypeOf(given) == type) given else Fixed(given, Target.Value);

        fn Each(comptime make: anytype) type {
            var types: [given.len]type = undefined;
            for (&types, 0..) |*One, index| One.* = @TypeOf(make(index));

            return @Tuple(&types);
        }

        pub fn each(comptime make: anytype) Each(make) {
            var result: Each(make) = undefined;
            for (0..given.len) |index| result[index] = make(index);

            return result;
        }

        pub fn indexOf(owner: *const Target.Owner, value: Target.Value) ?usize {
            for (Options.all(owner), 0..) |*option, index|
                if (ui.motion.same(Target.Value, Options.valueOf(option), value)) return index;

            return null;
        }

        pub fn chosenOf(owner: *const Target.Owner) ?usize {
            return indexOf(owner, Target.get(owner));
        }

        pub fn pick(
            self: *Self,
            tap: ui.input.Tap,
            owner: *Target.Owner,
            disabling: *const Disabled,
        ) Outcome {
            if (tap.from_keyboard) return .ignored;
            if (disabling.on) return .taken;

            return put(owner, self.indexAt(tap.at.x));
        }

        pub fn press(
            _: *Self,
            key: ui.input.KeyPress,
            owner: *Target.Owner,
            disabling: *const Disabled,
        ) Outcome {
            if (key.phase == .up or disabling.on) return .ignored;
            if (!key.modifiers.eql(.{})) return .ignored;

            const chosen = chosenOf(owner);

            return put(owner, switch (key.key) {
                .arrow_left => if (chosen) |index| index -| 1 else std.math.maxInt(usize),
                .arrow_right => if (chosen) |index| index + 1 else 0,
                else => return .ignored,
            });
        }

        fn put(owner: *Target.Owner, wanted: usize) Outcome {
            const options = Options.all(owner);
            if (options.len == 0) return .ignored;

            const index = @min(wanted, options.len - 1);
            if (chosenOf(owner) == index) return .taken;

            Target.set(owner, Options.valueOf(&options[index]));

            return .changed;
        }
    };
}
