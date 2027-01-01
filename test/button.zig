const c = @import("component");
const ButtonSize = c.tokens.ButtonSize;
const ui = c.ui;
const Runtime = ui.runtime.Runtime;
const std = @import("std");

const sizes = [_]ButtonSize{ .l, .md, .s };

fn Sized(comptime size: ButtonSize, comptime body: anytype) type {
    return struct {
        extent: ui.Extent = .{},

        const Self = @This();

        pub const view = c.themed(themeOf, ui.row(.{
            ui.modifiers.onSize(c.button(body).size(size), fit),
        }));

        fn themeOf() c.Theme {
            return .{};
        }

        fn fit(self: *Self, extent: ui.Extent) void {
            self.extent = extent;
        }

        fn measure() !ui.Extent {
            const rt = try std.testing.allocator.create(Runtime);
            defer std.testing.allocator.destroy(rt);
            rt.* = .init(std.testing.allocator);
            defer rt.deinit();

            const tree: ui.tree.Tree(Self) = try .create(rt, .{});
            defer tree.destroy();
            _ = tree.update(.{
                .width = 400,
                .height = 300,
            });

            return tree.state().extent;
        }
    };
}

test "a button is as tall as its size, and one with only an icon is a square" {
    inline for (sizes) |size| {
        const text = try Sized(size, .{c.text("Open")}).measure();
        try std.testing.expectEqual(size.height, text.height);

        const icon = try Sized(size, .{c.icon(.diskette)}).measure();
        try std.testing.expectEqual(size.height, icon.height);
        try std.testing.expectEqual(size.height, icon.width);
    }
}

test "no button is round all the way" {
    for (sizes) |size| try std.testing.expect(size.radius * 2 < size.height);
}
