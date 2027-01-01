const std = @import("std");
const ui = @import("ui");
const Box = ui.layout.Box;
const Constraint = ui.Constraint;
const Extent = ui.Extent;
const Painter = ui.layout.Painter;
const Runtime = ui.runtime.Runtime;

const Transition = @import("../design/tokens.zig").Transition;

const Chosen = struct {
    index: ?usize,
};

const Look = struct {
    opacity: f32 = 1,
    scale: f32 = 1,
    offset: ui.Point = .{},
};

const looking_spec = struct {
    pub const Values = struct { look: Look = .{} };
    pub const effects = .{ .look = ui.blueprint.Change.paint };

    pub fn Node(Inner: type) type {
        return struct {
            box: Box = .{},
            values: Values = .{},
            children: struct { Inner },

            const Self = @This();

            pub const hollow = true;

            pub fn measure(self: *Self, rt: *Runtime, constraint: Constraint) Extent {
                return ui.layout.measure(&self.children[0], rt, constraint);
            }

            pub fn absent(self: *Self) bool {
                return ui.layout.isAbsent(&self.children[0]);
            }

            pub fn paint(self: *Self, painter: *Painter, at: ui.Point) void {
                const look = self.values.look;
                const opacity = std.math.clamp(look.opacity, 0, 1);
                if (opacity == 0) return;

                const place = at.plus(look.offset);
                if (opacity == 1 and look.scale == 1) return ui.layout.paintInside(self, painter, place);

                const size = self.box.size;
                painter.canvas.push(.{
                    .opacity = opacity,
                    .scale = look.scale,
                    .origin = .{
                        .x = place.x + size.width / 2,
                        .y = place.y + size.height / 2,
                    },
                });
                ui.layout.paintInside(self, painter, place);
                painter.canvas.pop();
            }
        };
    }
};

fn Moved(comptime how: Transition, comptime index: usize, comptime content: anytype) type {
    return struct {
        const pace = ui.tween(.{
            .duration = how.duration,
            .curve = how.curve,
        });

        const view = ui.modifiers.around(
            looking_spec,
            ui.when(isShown, content)
                .linger(how.duration),
            "look",
            ui.animate(lookOf, pace),
        );

        fn isShown(chosen: *const Chosen) bool {
            return chosen.index == index;
        }

        fn lookOf(chosen: *const Chosen) Look {
            if (chosen.index == index) return .{};

            const side: f32 = if (index < (chosen.index orelse 0)) -1 else 1;

            return .{
                .opacity = 0,
                .scale = how.scale,
                .offset = .{
                    .x = how.from.x * side,
                    .y = how.from.y * side,
                },
            };
        }
    };
}

fn Choosing(Flow: type) type {
    const params = @typeInfo(@TypeOf(Flow.call)).@"fn".param_types;

    return switch (params.len) {
        0 => struct {
            fn ask() Chosen {
                return .{ .index = Flow.pick(Flow.call()) };
            }
        },
        1 => struct {
            fn ask(first: params[0].?) Chosen {
                return .{ .index = Flow.pick(Flow.call(first)) };
            }
        },
        2 => struct {
            fn ask(first: params[0].?, second: params[1].?) Chosen {
                return .{ .index = Flow.pick(Flow.call(first, second)) };
            }
        },
        else => @compileError("a function for .when or .select takes at most two parameters"),
    };
}

fn When(comptime condition: anytype, comptime how: Transition, comptime content: anytype) type {
    return struct {
        const Flow = @TypeOf(ui.when(condition, content));
        const view = ui.provide(Choosing(Flow).ask, Moved(how, 0, content).view);
    };
}

/// Like `ui.when`, with a transition when the content comes and goes.
pub fn when(
    comptime condition: anytype,
    comptime how: Transition,
    comptime content: anytype,
) @TypeOf(When(condition, how, content).view) {
    return When(condition, how, content).view;
}

const NoValues: type = struct {};

fn LayersNode(Inner: type) type {
    return struct {
        box: Box = .{},
        values: NoValues = .{},
        children: Inner,

        const Self = @This();

        // A `ui.stack` would drop the smallest size, and with it the room that
        // a `ui.select` hands on to its content.
        pub fn measure(self: *Self, rt: *Runtime, constraint: Constraint) Extent {
            var size: Extent = .{};
            inline for (&self.children) |*child| {
                const layer = ui.layout.measure(child, rt, constraint);
                size = .{
                    .width = @max(size.width, layer.width),
                    .height = @max(size.height, layer.height),
                };
            }

            return size;
        }
    };
}

fn Layers(Inner: type) type {
    return struct {
        values: Values = .{},
        children: Inner,

        pub const kind: ui.blueprint.Kind = .view;
        pub const Values: type = NoValues;
        pub const Bound: type = ui.blueprint.Unbound(Values);
        pub const effects = .{};
        pub const Node: type = LayersNode(ui.blueprint.Nodes(Inner));
    };
}

fn Select(comptime choice: anytype, comptime how: Transition, comptime contents: anytype) type {
    return struct {
        const Flow = @TypeOf(ui.select(choice, contents));

        const layers = tuple: {
            var types: [contents.len]type = undefined;
            for (&types, contents, 0..) |*Layer, content, index|
                Layer.* = @TypeOf(Moved(how, index, content).view);

            var result: @Tuple(&types) = undefined;
            for (contents, 0..) |content, index|
                result[index] = Moved(how, index, content).view;

            break :tuple result;
        };

        const view = ui.provide(Choosing(Flow).ask, Layers(@TypeOf(layers)){ .children = layers });
    };
}

/// Like `ui.select`, with a transition when the content changes. Going back to
/// an earlier content turns the direction around.
pub fn select(
    comptime choice: anytype,
    comptime how: Transition,
    comptime contents: anytype,
) @TypeOf(Select(choice, how, contents).view) {
    return Select(choice, how, contents).view;
}
