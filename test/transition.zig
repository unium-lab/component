const c = @import("component");
const ui = c.ui;
const Runtime = ui.runtime.Runtime;
const std = @import("std");

const Page = enum {
    first,
    second,
};

const App = struct {
    open: bool = true,
    page: Page = .first,
    panel_taps: u32 = 0,
    back_taps: u32 = 0,
    page_taps: [2]u32 = @splat(0),
    page_sizes: [2]ui.Extent = @splat(.{}),
    row: ui.Extent = .{},

    const gap = 10;
    const side = 100;
    const page_y = side + 50;
    const covering = true;

    pub const view = ui.column(.{
        ui.row(.{
            ui.row(.{
                ui.stack(.{
                    ui.shape(.rectangle)
                        .onTap(tapBack),
                    c.when(isOpen, .pop, ui.shape(.rectangle)
                        .onTap(tapPanel))
                        .cover(covering),
                })
                    .frame(.{
                    .width = side,
                    .height = side,
                }),
                c.when(isOpen, .fade, ui.shape(.rectangle)
                    .frame(.{
                    .width = side,
                    .height = side,
                })),
            })
                .gap(gap)
                .onSize(fitRow),
        }),
        c.select(pageOf, .slide, .{
            Body(0){},
            Body(1){},
        })
            .flex(1),
    })
        .cross(.stretch);

    fn Body(comptime index: usize) type {
        return struct {
            pub const view = ui.row(.{})
                .onTap(tap)
                .onSize(fit);

            fn tap(self: *App) void {
                self.page_taps[index] += 1;
            }

            fn fit(self: *App, size: ui.Extent) void {
                self.page_sizes[index] = size;
            }
        };
    }

    fn isOpen(self: *const App) bool {
        return self.open;
    }

    fn pageOf(self: *const App) Page {
        return self.page;
    }

    fn tapBack(self: *App) void {
        self.back_taps += 1;
    }

    fn tapPanel(self: *App) void {
        self.panel_taps += 1;
    }

    fn fitRow(self: *App, size: ui.Extent) void {
        self.row = size;
    }
};

const Scene = struct {
    rt: *Runtime,
    tree: ui.tree.Tree(App),

    const size: ui.Extent = .{
        .width = 400,
        .height = 300,
    };

    fn init() !Scene {
        const rt = try std.testing.allocator.create(Runtime);
        rt.* = .init(std.testing.allocator);
        const scene: Scene = .{
            .rt = rt,
            .tree = try .create(rt, .{}),
        };
        scene.pass(0);

        return scene;
    }

    fn deinit(self: Scene) void {
        self.tree.destroy();
        self.rt.deinit();
        std.testing.allocator.destroy(self.rt);
    }

    fn app(self: Scene) *App {
        return self.tree.state();
    }

    fn change(self: Scene) void {
        self.tree.region.header.mark(&ui.tree.Site(App, void, 0).masks.owner[0]);
        self.pass(0);
    }

    fn pass(self: Scene, seconds: f64) void {
        self.rt.now += seconds;
        for (0..2) |_| _ = self.tree.update(size);
    }

    fn click(self: Scene, y: f32) void {
        for ([_]ui.input.PointerPhase{
            .down,
            .up,
        }) |phase| {
            self.rt.events.button(.{
                .phase = phase,
                .at = .{
                    .x = 50,
                    .y = y,
                },
            });
        }
        self.pass(0);
    }
};

test "content leaves its place once it is out, and lets the pointer through on its way" {
    const scene: Scene = try .init();
    defer scene.deinit();

    const app = scene.app();
    scene.click(50);
    try std.testing.expectEqual(@as(u32, 1), app.panel_taps);
    try std.testing.expectEqual(@as(f32, App.side * 2 + App.gap), app.row.width);

    app.open = false;
    scene.change();
    scene.pass(0.1);
    scene.click(50);
    try std.testing.expectEqual(@as(u32, 1), app.back_taps);
    try std.testing.expectEqual(@as(f32, App.side * 2 + App.gap), app.row.width);

    scene.pass(0.1);
    try std.testing.expectEqual(@as(f32, App.side), app.row.width);
    try std.testing.expectEqual(@as(u32, 1), app.panel_taps);
}

test "only the new content is reached, and it fills the place" {
    const scene: Scene = try .init();
    defer scene.deinit();

    const app = scene.app();
    app.page = .second;
    scene.change();
    scene.click(App.page_y);
    try std.testing.expectEqualSlices(u32, &.{ 0, 1 }, &app.page_taps);
    for (app.page_sizes) |shown| {
        try std.testing.expectEqual(@as(f32, 400), shown.width);
        try std.testing.expectEqual(@as(f32, 200), shown.height);
    }
}

test "the frames stop once a transition is over" {
    const scene: Scene = try .init();
    defer scene.deinit();

    scene.app().page = .second;
    scene.change();
    try std.testing.expect(scene.tree.update(Scene.size));

    scene.pass(0.2);
    try std.testing.expect(!scene.tree.update(Scene.size));
}
