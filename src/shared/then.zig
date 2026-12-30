const Disabled = @import("disabled.zig").Disabled;

pub const Outcome = enum {
    changed,
    ignored,
    taken,
};

fn Handler(Self: type, Event: type, Owner: type) type {
    return fn (*Self, Event, *Owner, *const Disabled) Outcome;
}

// An action in a handler of its own would hold the pointer instead of the part.
pub fn Then(
    Self: type,
    Event: type,
    Owner: type,
    comptime handler: Handler(Self, Event, Owner),
    comptime action: anytype,
) type {
    const params = @typeInfo(@TypeOf(action)).@"fn".param_types;

    return switch (params.len) {
        0 => struct {
            pub fn run(self: *Self, event: Event, owner: *Owner, disabling: *const Disabled) bool {
                const outcome = handler(self, event, owner, disabling);
                if (outcome == .changed) _ = action();

                return outcome != .ignored;
            }
        },
        1 => struct {
            pub fn run(
                self: *Self,
                event: Event,
                owner: *Owner,
                disabling: *const Disabled,
                first: params[0].?,
            ) bool {
                const outcome = handler(self, event, owner, disabling);
                if (outcome == .changed) _ = action(first);

                return outcome != .ignored;
            }
        },
        2 => struct {
            // zlinter-disable max_positional_args - ui fills in each parameter by its type.
            pub fn run(
                self: *Self,
                event: Event,
                owner: *Owner,
                disabling: *const Disabled,
                first: params[0].?,
                second: params[1].?,
            ) bool {
                const outcome = handler(self, event, owner, disabling);
                if (outcome == .changed) _ = action(first, second);

                return outcome != .ignored;
            }
        },
        else => @compileError("a function for .on takes at most two parameters"),
    };
}
