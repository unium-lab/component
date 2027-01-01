const c = @import("component");
const ui = c.ui;
const Runtime = ui.runtime.Runtime;
const std = @import("std");

const Page = enum {
    a,
    b,
    c,
    d,
    e,
};

const Pages = struct {
    page: Page = .a,
    passed: u32 = 0,

    const Tabs = @TypeOf(tabs);
    const tabs = c.tabs(.{
        c.tab(.{})
            .value(.a),
        c.tab(.{})
            .value(.b),
        c.tab(.{})
            .value(.c),
        c.tab(.{})
            .value(.d),
        c.tab(.{})
            .value(.e),
    })
        .bind(c.at(Pages, "page"));

    pub const view = c.themed(themeOf, ui.column(.{tabs})
        .onWheel(pass));

    fn themeOf() c.Theme {
        return .{};
    }

    fn pass(self: *Pages, _: ui.input.Wheel) void {
        self.passed += 1;
    }

    fn open(self: *Pages, page: Page) void {
        self.page = page;
    }
};

const File = struct {
    id: u32,
    name: []const u8 = "",

    fn idOf(self: *const File) u32 {
        return self.id;
    }

    fn nameOf(self: *const File) []const u8 {
        return self.name;
    }
};

const Files = struct {
    held: [8]File = undefined,
    count: usize = 0,
    current: ?u32 = null,
    changes: u32 = 0,
    locked: bool = false,
    height: f32 = 0,

    const Tabs = @TypeOf(tabs);
    const tabs = c.tabsOf(all, c.tab(.{c.text(File.nameOf)})
        .value(File.idOf))
        .bind(c.at(Files, "current"))
        .on(change)
        .onClose(close)
        .disable(isLocked);

    pub const view = c.themed(themeOf, ui.column(.{ui.modifiers.onSize(tabs, measure)}));

    fn of(count: u32) Files {
        var files: Files = .{};
        for (0..count) |index| files.add(@intCast(index));

        return files;
    }

    fn themeOf() c.Theme {
        return .{};
    }

    fn all(self: *const Files) []const File {
        return self.held[0..self.count];
    }

    fn isLocked(self: *const Files) bool {
        return self.locked;
    }

    fn change(self: *Files) void {
        self.changes += 1;
    }

    fn measure(self: *Files, size: ui.Extent) void {
        self.height = size.height;
    }

    fn add(self: *Files, id: u32) void {
        self.held[self.count] = .{ .id = id };
        self.count += 1;
    }

    fn open(self: *Files, id: u32) void {
        self.add(id);
        self.current = id;
    }

    fn rename(self: *Files, name: []const u8) void {
        self.held[0].name = name;
    }

    fn close(self: *Files, file: *const File) void {
        const index = for (self.all(), 0..) |held, index| {
            if (held.id == file.id) break index;
        } else return;

        @memmove(self.held[index .. self.count - 1], self.held[index + 1 .. self.count]);
        self.count -= 1;
        if (self.current == file.id) self.current = null;
    }

    fn expect(self: *const Files, ids: []const u32) !void {
        var found: [8]u32 = undefined;
        for (self.all(), found[0..self.count]) |file, *id| id.* = file.id;

        try std.testing.expectEqualSlices(u32, ids, found[0..self.count]);
    }
};

const pitch = 168;
const narrow = 400;
const wide = 1000;

fn endOf(count: comptime_int) f32 {
    return 8 + pitch * count - narrow;
}

fn find(T: type, node: anytype) ?*const T {
    const Node = @TypeOf(node.*);
    if (@hasField(Node, "state") and @FieldType(Node, "state") == T) return &node.state;

    if (@hasField(Node, "values")) {
        const values = @typeInfo(@FieldType(Node, "values")).@"struct";
        inline for (values.field_names, values.field_types) |name, Value|
            if (Value == T) return &@field(node.values, name);
    }
    if (@hasField(Node, "rows")) {
        for (node.rows.items) |row|
            if (find(T, &row.region.node)) |found| return found;
    }
    if (@hasField(Node, "children")) {
        inline for (0..node.children.len) |index|
            if (find(T, &node.children[index])) |found| return found;
    }

    return null;
}

fn Scene(Root: type) type {
    return struct {
        rt: *Runtime,
        tree: ui.tree.Tree(Root),

        const Self = @This();

        fn init(root: Root) !Self {
            const rt = try std.testing.allocator.create(Runtime);
            rt.* = .init(std.testing.allocator);
            const scene: Self = .{
                .rt = rt,
                .tree = try .create(rt, root),
            };
            scene.resize(narrow);

            return scene;
        }

        fn deinit(self: Self) void {
            self.tree.destroy();
            self.rt.deinit();
            std.testing.allocator.destroy(self.rt);
        }

        fn state(self: Self) *Root {
            return self.tree.state();
        }

        fn found(self: Self, T: type) T {
            return find(T, &self.tree.region.node).?.*;
        }

        fn offset(self: Self) f32 {
            return self.found(Root.Tabs).offset;
        }

        fn resize(self: Self, width: f32) void {
            _ = self.tree.update(.{
                .width = width,
                .height = 100,
            });
        }

        fn settle(self: Self) void {
            const size = self.rt.window;
            _ = self.tree.update(size);
            self.rt.now += 1;
            _ = self.tree.update(size);
        }

        fn button(self: Self, phase: ui.input.PointerPhase, x: f32) void {
            self.rt.events.button(.{
                .phase = phase,
                .at = .{
                    .x = x,
                    .y = 24,
                },
            });
        }

        fn click(self: Self, x: f32) void {
            for ([_]ui.input.PointerPhase{ .down, .up }) |phase| {
                self.button(phase, x);
                self.settle();
            }
        }

        fn press(self: Self, key: ui.input.Key) void {
            self.rt.events.key(.{ .key = key });
            self.settle();
        }

        fn turn(self: Self, wheel: ui.input.Wheel) void {
            var given = wheel;
            given.at = .{
                .x = 100,
                .y = 24,
            };
            self.rt.events.wheel(given);
            self.settle();
        }

        fn change(self: Self, comptime func: anytype, args: anytype) void {
            self.tree.change(func, args);
            self.settle();
        }
    };
}

test "a click between two tabs picks the nearer one, and one behind the last picks nothing" {
    const parting = pitch + 4;
    const scene: Scene(Pages) = try .init(.{ .page = .e });
    defer scene.deinit();

    scene.resize(wide);
    scene.click(parting + 1);
    try std.testing.expectEqual(Page.b, scene.state().page);
    scene.click(parting - 1);
    try std.testing.expectEqual(Page.a, scene.state().page);
    scene.click(wide - 1);
    try std.testing.expectEqual(Page.a, scene.state().page);
}

test "the wheel scrolls the tabs, and at the ends it is left to the views around" {
    const scene: Scene(Pages) = try .init(.{});
    defer scene.deinit();

    scene.turn(.{
        .y = -1,
        .lines = true,
    });
    try std.testing.expectEqual(@as(f32, pitch), scene.offset());
    scene.turn(.{
        .x = 30,
        .y = 2,
    });
    try std.testing.expectEqual(@as(f32, pitch + 30), scene.offset());
    scene.turn(.{
        .x = 1,
        .y = 28,
    });
    try std.testing.expectEqual(@as(f32, pitch + 2), scene.offset());
    scene.turn(.{ .x = 900 });
    try std.testing.expectEqual(endOf(5), scene.offset());
    try std.testing.expectEqual(@as(u32, 0), scene.state().passed);

    scene.turn(.{ .x = 900 });
    scene.turn(.{
        .x = -900,
        .modifiers = .{ .ctrl = true },
    });
    try std.testing.expectEqual(@as(u32, 2), scene.state().passed);
    try std.testing.expectEqual(endOf(5), scene.offset());

    scene.click(narrow - 10);
    try std.testing.expectEqual(Page.e, scene.state().page);
}

test "a tab that is chosen is shown with a piece of the next one" {
    const scene: Scene(Pages) = try .init(.{});
    defer scene.deinit();

    scene.press(.tab);
    scene.press(.arrow_right);
    try std.testing.expectEqual(@as(f32, 0), scene.offset());
    scene.press(.arrow_right);
    try std.testing.expectEqual(@as(f32, 136), scene.offset());

    scene.click(narrow - 10);
    try std.testing.expectEqual(Page.d, scene.state().page);
    try std.testing.expectEqual(@as(f32, 136 + pitch), scene.offset());
    scene.click(100);
    try std.testing.expectEqual(Page.c, scene.state().page);
    try std.testing.expectEqual(@as(f32, 136 + pitch), scene.offset());
}

test "a tab that was scrolled away is shown when it is chosen again" {
    const scene: Scene(Pages) = try .init(.{});
    defer scene.deinit();

    scene.turn(.{ .x = 900 });
    try std.testing.expectEqual(endOf(5), scene.offset());
    scene.change(Pages.open, .{.e});
    scene.change(Pages.open, .{.a});
    try std.testing.expectEqual(@as(f32, 0), scene.offset());
}

test "the chosen tab stays in view when the window is resized" {
    const scene: Scene(Pages) = try .init(.{ .page = .c });
    defer scene.deinit();

    try std.testing.expectEqual(@as(f32, 136), scene.offset());
    scene.resize(300);
    try std.testing.expectEqual(@as(f32, 236), scene.offset());
    scene.resize(100);
    try std.testing.expectEqual(@as(f32, 374), scene.offset());
    scene.resize(wide);
    try std.testing.expectEqual(@as(f32, 0), scene.offset());
    scene.resize(wide);
    try std.testing.expect(!scene.tree.update(scene.rt.window));
}

// In the middle of the button of the first tab.
const close_x = 152;

test "the button of a tab closes it, and the next one comes under the pointer" {
    const scene: Scene(Files) = try .init(.of(6));
    defer scene.deinit();

    scene.click(close_x - 50);
    for (0..3) |_| scene.click(close_x + pitch);

    try scene.state().expect(&.{ 0, 4, 5 });
    try std.testing.expectEqual(@as(?u32, 0), scene.state().current);
    try std.testing.expectEqual(@as(u32, 1), scene.state().changes);
}

test "a press on the button of a tab does not press the tab" {
    const scene: Scene(Files) = try .init(.of(1));
    defer scene.deinit();

    scene.button(.down, close_x);
    scene.settle();
    try std.testing.expectEqual(@as(f32, 0), scene.found(ui.Scale).inset);
    scene.button(.up, close_x - 50);
    scene.button(.down, close_x - 50);
    scene.settle();
    try std.testing.expectEqual(c.tokens.press.inset, scene.found(ui.Scale).inset);
}

test "at the end, closing a tab brings the one before under the pointer at once" {
    const scene: Scene(Files) = try .init(.of(5));
    defer scene.deinit();

    scene.turn(.{
        .y = -9,
        .lines = true,
    });
    try std.testing.expectEqual(endOf(5), scene.offset());

    const last = narrow - 24;
    for (0..2) |_| {
        scene.button(.down, last);
        scene.button(.up, last);
        scene.resize(narrow);
    }
    try scene.state().expect(&.{ 0, 1, 2 });
    try std.testing.expectEqual(endOf(3), scene.offset());
}

test "a click on the piece of the tab before picks it, although its button is there" {
    var files: Files = .of(5);
    files.current = 2;
    const scene: Scene(Files) = try .init(files);
    defer scene.deinit();

    scene.click(10);
    try std.testing.expectEqual(@as(?u32, 1), scene.state().current);
    scene.click(10);
    try std.testing.expectEqual(@as(?u32, 0), scene.state().current);
    try scene.state().expect(&.{ 0, 1, 2, 3, 4 });
}

test "a double click on a tab does not close it when its button comes under the pointer" {
    const scene: Scene(Files) = try .init(.of(3));
    defer scene.deinit();

    const cut = narrow - 20;
    for (0..3) |_| scene.click(cut);
    try std.testing.expectEqual(@as(?u32, 2), scene.state().current);
    try scene.state().expect(&.{ 0, 1, 2 });

    scene.click(cut - 5);
    try scene.state().expect(&.{ 0, 1 });
}

test "a tab that is opened and chosen comes into view" {
    const scene: Scene(Files) = try .init(.of(4));
    defer scene.deinit();

    scene.change(Files.add, .{4});
    try std.testing.expectEqual(@as(f32, 0), scene.offset());
    scene.change(Files.open, .{5});
    try std.testing.expectEqual(endOf(6), scene.offset());
    scene.press(.tab);
    scene.press(.arrow_left);
    try std.testing.expectEqual(@as(?u32, 4), scene.state().current);
}

test "the left key begins at the last tab when none is chosen" {
    const scene: Scene(Files) = try .init(.of(5));
    defer scene.deinit();

    scene.press(.tab);
    scene.press(.arrow_left);
    try std.testing.expectEqual(@as(?u32, 4), scene.state().current);
    try std.testing.expectEqual(endOf(5), scene.offset());
}

test "the keys go from the tabs to the buttons, which come into view" {
    const scene: Scene(Files) = try .init(.of(5));
    defer scene.deinit();

    for (0..6) |_| scene.press(.tab);
    try std.testing.expectEqual(endOf(5), scene.offset());
    scene.press(.enter);
    try scene.state().expect(&.{ 0, 1, 2, 3 });

    scene.press(.tab);
    try std.testing.expectEqual(@as(f32, 0), scene.offset());
    scene.press(.arrow_right);
    try std.testing.expectEqual(@as(?u32, 0), scene.state().current);
}

test "disabled tabs are neither closed nor chosen" {
    var files: Files = .of(3);
    files.locked = true;
    const scene: Scene(Files) = try .init(files);
    defer scene.deinit();

    scene.click(close_x);
    scene.press(.enter);
    scene.click(close_x - 50);
    scene.press(.arrow_right);
    try scene.state().expect(&.{ 0, 1, 2 });
    try std.testing.expectEqual(@as(?u32, null), scene.state().current);
}

test "tabs without any tab keep their height and take no focus" {
    const scene: Scene(Files) = try .init(.of(1));
    defer scene.deinit();

    const height = scene.state().height;
    scene.click(close_x);
    try scene.state().expect(&.{});
    try std.testing.expectEqual(height, scene.state().height);
    scene.press(.tab);
    try std.testing.expectEqual(@as(?usize, null), scene.rt.events.focused);

    scene.change(Files.add, .{7});
    scene.press(.tab);
    scene.press(.arrow_right);
    try std.testing.expectEqual(@as(?u32, 7), scene.state().current);
}

test "input that comes before the closed tabs are gone does nothing" {
    const scene: Scene(Files) = try .init(.of(1));
    defer scene.deinit();

    scene.press(.tab);
    scene.tree.change(Files.close, .{&File{ .id = 0 }});
    scene.rt.events.key(.{ .key = .arrow_right });
    for ([_]ui.input.PointerPhase{ .down, .up }) |phase| scene.button(phase, 20);
    scene.settle();
    try std.testing.expectEqual(@as(?u32, null), scene.state().current);
}

test "a tab shows a new text, in the place of the old one or after that was freed" {
    const pages = std.heap.page_allocator;
    const name = try pages.dupe(u8, "a");
    var files: Files = .of(1);
    files.held[0].name = name;
    const scene: Scene(Files) = try .init(files);
    defer scene.deinit();

    try std.testing.expectEqualStrings("a", scene.found([]const u8));
    name[0] = 'b';
    scene.change(Files.rename, .{name});
    try std.testing.expectEqualStrings("b", scene.found([]const u8));

    pages.free(name);
    scene.change(Files.rename, .{"c"});
    try std.testing.expectEqualStrings("c", scene.found([]const u8));
}

test "tabs that can be closed do not move before something is touched" {
    var files: Files = .of(5);
    files.current = 4;
    const scene: Scene(Files) = try .init(files);
    defer scene.deinit();

    try std.testing.expectEqual(endOf(5), scene.offset());
    _ = scene.tree.update(scene.rt.window);
    try std.testing.expect(!scene.tree.update(scene.rt.window));
}
