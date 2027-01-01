const c = @import("component");
const ui = c.ui;
const Runtime = ui.runtime.Runtime;
const std = @import("std");

const Plan = enum {
    lifetime,
    monthly,
    yearly,
};

const Page = enum {
    display,
    general,
    sound,
};

const Form = struct {
    presses: u32 = 0,
    changes: u32 = 0,
    locked: bool = false,
    agreed: bool = false,
    notify: bool = false,
    plan: Plan = .monthly,
    volume: f32 = 50,
    page: Page = .general,

    const width = 200;
    const button_y = 16;
    const checkbox_y = 42;
    const toggle_y = 64;
    const combobox_y = 92;
    const slider_y = 118;
    // Nothing paints in a test, so the list stays at the top left corner, and
    // without fonts a row is only as high as its padding.
    const row_y = 14;
    const row_height = 12;
    const tabs_y = 152;
    const tab_pitch = 168;

    pub const view = c.themed(themeOf, ui.column(.{
        c.button(.{c.icon(.diskette)})
            .on(press)
            .disable(isLocked),
        c.checkbox(.{})
            .bind(c.at(Form, "agreed"))
            .on(change)
            .disable(isLocked),
        c.toggle(.{})
            .bind(c.at(Form, "notify"))
            .on(change)
            .disable(isLocked),
        c.combobox(.{
            c.option(.{c.text("Monthly")})
                .value(.monthly),
            c.option(.{c.text("Yearly")})
                .value(.yearly),
            c.option(.{c.text("Lifetime")})
                .value(.lifetime),
        })
            .bind(c.at(Form, "plan"))
            .on(change)
            .disable(isLocked)
            .size(width),
        c.slider()
            .bind(c.at(Form, "volume"))
            .step(5)
            .on(change)
            .disable(isLocked)
            .size(width),
        c.tabs(.{
            c.tab(.{c.text("General")})
                .value(.general),
            c.tab(.{c.text("Display")})
                .value(.display),
            c.tab(.{c.text("Sound")})
                .value(.sound),
        })
            .bind(c.at(Form, "page"))
            .on(change)
            .disable(isLocked),
    }));

    fn themeOf() c.Theme {
        return .{};
    }

    fn isLocked(self: *const Form) bool {
        return self.locked;
    }

    fn press(self: *Form) void {
        self.presses += 1;
    }

    fn change(self: *Form) void {
        self.changes += 1;
    }
};

const Scene = struct {
    rt: *Runtime,
    tree: ui.tree.Tree(Form),

    const size: ui.Extent = .{
        .width = 400,
        .height = 300,
    };

    fn init(given: Form) !Scene {
        const rt = try std.testing.allocator.create(Runtime);
        rt.* = .init(std.testing.allocator);
        const scene: Scene = .{
            .rt = rt,
            .tree = try .create(rt, given),
        };
        _ = scene.tree.update(size);

        return scene;
    }

    fn deinit(self: Scene) void {
        self.tree.destroy();
        self.rt.deinit();
        std.testing.allocator.destroy(self.rt);
    }

    fn form(self: Scene) *Form {
        return self.tree.state();
    }

    fn settle(self: Scene) void {
        _ = self.tree.update(size);
        self.rt.now += 1;
        _ = self.tree.update(size);
    }

    fn button(self: Scene, phase: ui.input.PointerPhase, x: f32, y: f32) void {
        self.rt.events.button(.{
            .phase = phase,
            .at = .{
                .x = x,
                .y = y,
            },
        });
        self.settle();
    }

    fn move(self: Scene, x: f32, y: f32) void {
        self.rt.events.pointerMoved(.{
            .x = x,
            .y = y,
        });
        self.settle();
    }

    fn click(self: Scene, y: f32) void {
        self.clickAt(10, y);
    }

    fn clickAt(self: Scene, x: f32, y: f32) void {
        self.button(.down, x, y);
        self.button(.up, x, y);
    }

    fn press(self: Scene, key: ui.input.Key) void {
        self.rt.events.key(.{ .key = key });
        self.settle();
    }

    fn focus(self: Scene, stop: usize) void {
        for (0..stop) |_| self.press(.tab);
    }
};

test "a button runs on a click and on Enter" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.click(Form.button_y);
    scene.press(.enter);

    try std.testing.expectEqual(@as(u32, 2), scene.form().presses);
}

test "a checkbox and a toggle flip what they are bound to, then run their action" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.click(Form.checkbox_y);
    scene.click(Form.toggle_y);

    try std.testing.expect(scene.form().agreed);
    try std.testing.expect(scene.form().notify);
    try std.testing.expectEqual(@as(u32, 2), scene.form().changes);
}

test "a disabled part changes nothing and lets the focus go on" {
    const scene: Scene = try .init(.{ .locked = true });
    defer scene.deinit();

    for ([_]f32{
        Form.button_y,
        Form.checkbox_y,
        Form.toggle_y,
        Form.combobox_y,
        Form.slider_y,
    }) |y| {
        scene.click(y);
        scene.press(.arrow_down);
        scene.press(.enter);
    }
    scene.click(Form.row_y + Form.row_height);
    scene.clickAt(Form.tab_pitch * 1.5, Form.tabs_y);
    scene.press(.arrow_right);

    const form = scene.form();
    try std.testing.expectEqual(@as(u32, 0), form.presses);
    try std.testing.expectEqual(@as(u32, 0), form.changes);
    try std.testing.expectEqual(Plan.monthly, form.plan);
    try std.testing.expectEqual(@as(f32, 50), form.volume);
    try std.testing.expectEqual(Page.general, form.page);

    scene.form().locked = false;
    scene.tree.region.header.mark(&ui.tree.Site(Form, void, 0).masks.owner[0]);
    scene.settle();
    scene.click(Form.tabs_y);
    scene.press(.tab);
    scene.press(.enter);
    try std.testing.expectEqual(@as(u32, 1), form.presses);
}

test "every part is one stop of the focus" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.focus(7);
    scene.press(.enter);

    try std.testing.expectEqual(@as(u32, 1), scene.form().presses);
}

test "a click picks an option of a combobox" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.click(Form.combobox_y);
    try std.testing.expectEqual(Plan.monthly, scene.form().plan);

    scene.click(Form.row_y + Form.row_height);
    try std.testing.expectEqual(Plan.yearly, scene.form().plan);
    try std.testing.expectEqual(@as(u32, 1), scene.form().changes);

    scene.click(Form.checkbox_y);
    try std.testing.expect(scene.form().agreed);
}

test "a press outside closes a combobox and reaches nothing behind" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.click(Form.combobox_y);
    scene.click(Form.slider_y);
    try std.testing.expectEqual(@as(f32, 50), scene.form().volume);
    try std.testing.expectEqual(Plan.monthly, scene.form().plan);

    scene.click(Form.slider_y);
    try std.testing.expectEqual(@as(f32, 0), scene.form().volume);
}

test "the keys open a combobox, pick an option and close it" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.focus(4);
    scene.press(.arrow_down);
    scene.press(.arrow_down);
    scene.press(.arrow_down);
    scene.press(.arrow_down);
    scene.press(.enter);
    try std.testing.expectEqual(Plan.lifetime, scene.form().plan);
    try std.testing.expectEqual(@as(u32, 1), scene.form().changes);

    scene.press(.space);
    scene.press(.home);
    scene.press(.escape);
    try std.testing.expectEqual(Plan.lifetime, scene.form().plan);

    scene.press(.enter);
    scene.press(.enter);
    try std.testing.expectEqual(@as(u32, 1), scene.form().changes);

    scene.press(.enter);
    scene.press(.tab);
    scene.press(.end);
    try std.testing.expectEqual(@as(f32, 100), scene.form().volume);
}

test "a drag moves a slider by its step and stays within its ends" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.button(.down, 104, Form.slider_y);
    try std.testing.expectEqual(@as(f32, 50), scene.form().volume);
    try std.testing.expectEqual(@as(u32, 0), scene.form().changes);

    scene.move(104 + 184 * 0.21, Form.slider_y);
    try std.testing.expectEqual(@as(f32, 70), scene.form().volume);
    try std.testing.expectEqual(@as(u32, 1), scene.form().changes);

    scene.move(390, 250);
    try std.testing.expectEqual(@as(f32, 100), scene.form().volume);
    scene.button(.up, 390, 250);
    scene.move(10, Form.slider_y);
    try std.testing.expectEqual(@as(f32, 100), scene.form().volume);
}

test "a press on the knob keeps a value between two steps" {
    const scene: Scene = try .init(.{ .volume = 52 });
    defer scene.deinit();

    scene.button(.down, 108, Form.slider_y);
    scene.button(.up, 108, Form.slider_y);
    try std.testing.expectEqual(@as(f32, 52), scene.form().volume);
}

test "the keys move a slider" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    scene.focus(5);
    scene.press(.arrow_right);
    try std.testing.expectEqual(@as(f32, 55), scene.form().volume);
    scene.press(.arrow_down);
    scene.press(.page_down);
    try std.testing.expectEqual(@as(f32, 0), scene.form().volume);
    scene.press(.arrow_left);
    try std.testing.expectEqual(@as(u32, 3), scene.form().changes);
    scene.press(.end);
    try std.testing.expectEqual(@as(f32, 100), scene.form().volume);
}

test "a click picks a tab, and picking it again changes nothing" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    for (0..2) |_| scene.clickAt(Form.tab_pitch * 0.5, Form.tabs_y);
    try std.testing.expectEqual(@as(u32, 0), scene.form().changes);

    for (0..2) |_| scene.clickAt(Form.tab_pitch * 1.5, Form.tabs_y);
    try std.testing.expectEqual(Page.display, scene.form().page);
    try std.testing.expectEqual(@as(u32, 1), scene.form().changes);
}

test "the arrow keys move along tabs, and stop at the ends" {
    const scene: Scene = try .init(.{});
    defer scene.deinit();

    const form = scene.form();
    scene.focus(6);
    scene.press(.arrow_left);
    try std.testing.expectEqual(@as(u32, 0), form.changes);
    for (0..3) |_| scene.press(.arrow_right);
    try std.testing.expectEqual(Page.sound, form.page);
    try std.testing.expectEqual(@as(u32, 2), form.changes);
    scene.press(.enter);
    scene.press(.arrow_left);
    try std.testing.expectEqual(Page.display, form.page);
}

test "nothing moves before something is touched" {
    const scene: Scene = try .init(.{ .page = .sound });
    defer scene.deinit();

    _ = scene.tree.update(Scene.size);
    try std.testing.expect(!scene.tree.update(Scene.size));
}
