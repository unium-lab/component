const c = @import("component");
const ui = c.ui;
const Runtime = ui.runtime.Runtime;
const std = @import("std");

const List = struct {
    height: f32 = 1000,
    taps: u32 = 0,

    const Body = @TypeOf(c.scroll(.{content}));
    const content = ui.shape(.rectangle)
        .onTap(tap)
        .frame(sizeOf);

    pub const view = c.themed(themeOf, c.scroll(.{content}));

    fn themeOf() c.Theme {
        return .{};
    }

    fn sizeOf(self: *const List) ui.modifiers.FrameSize {
        return .{ .height = self.height };
    }

    fn tap(self: *List) void {
        self.taps += 1;
    }
};

const Scene = struct {
    rt: *Runtime,
    tree: ui.tree.Tree(List),

    const size: ui.Extent = .{
        .width = 300,
        .height = 200,
    };
    const end = 800;
    const thumb_x = size.width - 4;

    fn init(list: List) !Scene {
        const rt = try std.testing.allocator.create(Runtime);
        rt.* = .init(std.testing.allocator);
        const scene: Scene = .{
            .rt = rt,
            .tree = try .create(rt, list),
        };
        scene.settle();

        return scene;
    }

    fn deinit(self: Scene) void {
        self.tree.destroy();
        self.rt.deinit();
        std.testing.allocator.destroy(self.rt);
    }

    fn settle(self: Scene) void {
        _ = self.tree.update(size);
        self.rt.now += 1;
        _ = self.tree.update(size);
    }

    fn offset(self: Scene) f32 {
        const body: *const List.Body = &self.tree.region.node.children[0].children[0].children[0].state;

        return body.top();
    }

    fn shownThumb(self: Scene) f32 {
        const stack = &self.tree.region.node.children[0].children[0].children[0].children[0];

        return topOf(&stack.children[1]);
    }

    fn topOf(node: anytype) f32 {
        const Node = @TypeOf(node.*);
        const own = if (comptime ui.layout.isTransparent(Node)) 0 else node.box.at.y;
        const is_leaf = comptime !@hasField(Node, "children") or node.children.len == 0;

        return if (is_leaf) own else own + topOf(&node.children[0]);
    }

    fn turn(self: Scene, wheel: ui.input.Wheel) void {
        var given = wheel;
        given.at = .{
            .x = 100,
            .y = 100,
        };
        self.rt.events.wheel(given);
        self.settle();
    }

    fn press(self: Scene, key: ui.input.Key) void {
        self.rt.events.key(.{ .key = key });
        self.settle();
    }

    fn button(self: Scene, phase: ui.input.PointerPhase, at: ui.Point) void {
        self.rt.events.button(.{
            .phase = phase,
            .at = at,
        });
        self.settle();
    }
};

test "the wheel and the keys scroll within the content" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.turn(.{
        .y = -2,
        .lines = true,
    });
    try std.testing.expectEqual(@as(f32, 160), scene.offset());
    scene.turn(.{ .y = 10 });
    try std.testing.expectEqual(@as(f32, 150), scene.offset());

    scene.press(.page_down);
    try std.testing.expectEqual(@as(f32, 350), scene.offset());
    scene.press(.end);
    try std.testing.expectEqual(@as(f32, Scene.end), scene.offset());
    scene.press(.arrow_down);
    try std.testing.expectEqual(@as(f32, Scene.end), scene.offset());
    scene.press(.home);
    try std.testing.expectEqual(@as(f32, 0), scene.offset());
}

test "the wheel with Ctrl is left to the views around" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.turn(.{
        .y = -2,
        .lines = true,
        .modifiers = .{ .ctrl = true },
    });
    try std.testing.expectEqual(@as(f32, 0), scene.offset());
}

test "the thumb is dragged and a press beside it moves by a page" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.button(.down, .{
        .x = Scene.thumb_x,
        .y = 10,
    });
    scene.rt.events.pointerMoved(.{
        .x = 20,
        .y = 500,
    });
    scene.settle();
    try std.testing.expectEqual(@as(f32, Scene.end), scene.offset());
    scene.button(.up, .{
        .x = 20,
        .y = 500,
    });

    scene.button(.down, .{
        .x = Scene.thumb_x,
        .y = 10,
    });
    try std.testing.expectEqual(@as(f32, Scene.end - 200), scene.offset());
    scene.button(.up, .{
        .x = Scene.thumb_x,
        .y = 10,
    });
    try std.testing.expectEqual(@as(u32, 0), scene.tree.state().taps);
}

test "content that fits does not scroll and is reached beside the thumb" {
    const scene: Scene = try .init(.{ .height = 150 });
    defer scene.deinit();

    scene.press(.end);
    scene.turn(.{
        .y = -2,
        .lines = true,
    });
    try std.testing.expectEqual(@as(f32, 0), scene.offset());

    const at: ui.Point = .{
        .x = 100,
        .y = 100,
    };
    scene.button(.down, at);
    scene.button(.up, at);
    try std.testing.expectEqual(@as(u32, 1), scene.tree.state().taps);
}

test "the thumb is shown where it is grabbed" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    try std.testing.expectEqual(@as(f32, 2), scene.shownThumb());
    scene.press(.end);
    try std.testing.expectApproxEqAbs(@as(f32, 158.8), scene.shownThumb(), 0.01);
}
