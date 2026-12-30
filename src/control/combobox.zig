const std = @import("std");
const ui = @import("ui");
const Border = ui.gfx.Border;
const Color = ui.gfx.Color;

const Disabled = @import("../shared/disabled.zig").Disabled;
const icon = @import("../display/icon.zig").icon;
const ink_zig = @import("../shared/ink.zig");
const Ink = ink_zig.Ink;
const part = @import("../shared/part.zig");
const tokens = @import("../design/tokens.zig");
const space = tokens.space;
const Theme = tokens.Theme;

pub const natural_width: f32 = 200;

const inset = space.xs;
const gap = space.xs;
const hidden_scale: f32 = 0.95;
const duration: f32 = 0.15;
const fade = ui.tween(.{
    .duration = duration,
    .curve = .ease_out,
});

fn Option(comptime body: anytype, comptime chosen: anytype) type {
    return struct {
        const Self = @This();

        const content = body;
        const picked = chosen;

        pub const view = @compileError("an option goes in a combobox");

        pub fn value(_: Self, comptime to: anytype) Option(body, to) {
            return .{};
        }
    };
}

pub fn option(comptime body: anytype) Option(body, {}) {
    return .{};
}

fn Combobox(
    comptime options: anytype,
    Target: type,
    comptime action: anytype,
    comptime disabled: anytype,
    comptime width: f32,
) type {
    return struct {
        open: bool = false,
        active: ?usize = null,

        const Self = @This();

        const anchor = part.outlined(ui.row(.{
            ui.row(.{ui.select(chosenOf, each(Label))})
                .flex(1),
            icon(.alt_arrow_down),
        })
            .gap(space.s)
            .cross(.center)
            .padding(ui.Insets.xy(space.m, 0))
            .frame(.{
            .width = width,
            .height = tokens.button_height,
        }), part.sunkenOf, edgeOf, tokens.radius.l);

        const catcher = ui.when(isOpen, ui.overlay(.at(0, 0), ui.shape(.rectangle)
            .fill(Color.transparent)
            .onPointer(dismiss)));

        const surface = ui.shape(.rectangle)
            .fill(ui.animate(surfaceOf, tokens.motion))
            .stroke(ui.animate(edgeOf, tokens.motion))
            .radius(tokens.radius.l);

        const panel = ui.when(isOpen, ui.column(each(Row))
            .cross(.stretch)
            .padding(inset)
            .frame(.{ .width = width })
            .bg(surface)
            .padding(ui.Insets.xy(0, gap)))
            .linger(duration)
            .scale(ui.animate(scaleOf, fade))
            .opacity(ui.animate(opacityOf, fade));

        pub const view = if (Target == void)
            @compileError("a combobox needs .bind")
        else
            part.part(disabled, ink_zig.dimmed, ui.stack(.{
                catcher,
                anchor,
                ui.overlay(.bottom_left, panel),
            })
                .onKey(press)
                .onTap(part.guard)
                .onTap(tap)
                .onTap(action));

        pub fn bind(_: Self, comptime to: anytype) Combobox(options, @TypeOf(to), action, disabled, width) {
            return .{};
        }

        pub fn on(_: Self, comptime to: anytype) Combobox(options, Target, to, disabled, width) {
            return .{};
        }

        pub fn disable(_: Self, comptime to: anytype) Combobox(options, Target, action, to, width) {
            return .{};
        }

        pub fn size(_: Self, comptime to: f32) Combobox(options, Target, action, disabled, to) {
            return .{};
        }

        const values: [options.len]Target.Value = picked: {
            var result: [options.len]Target.Value = undefined;
            for (&result, options) |*value, given| value.* = @TypeOf(given).picked;

            break :picked result;
        };

        fn Label(comptime index: usize) type {
            return struct {
                pub const view = ui.row(@TypeOf(options[index]).content)
                    .gap(space.s)
                    .cross(.center);
            };
        }

        fn Row(comptime index: usize) type {
            return struct {
                pub const view = ui.row(.{
                    Label(index).view
                        .flex(1),
                    icon(.check)
                        .color(ui.animate(markOf, tokens.motion)),
                })
                    .gap(space.s)
                    .cross(.center)
                    .padding(ui.Insets.xy(space.s, 6))
                    .bg(ui.shape(.rectangle)
                        .fill(ui.animate(rowOf, tokens.motion))
                        .radius(tokens.radius.l - inset))
                    .onPointer(aim)
                    .onHover(hover);

                fn markOf(owner: *const Target.Owner, ink: *const Ink) Color {
                    return if (chosenOf(owner) == index) ink.color else ink.color.alpha(0);
                }

                fn rowOf(self: *const Self, theme: *const Theme) Color {
                    const palette = theme.palette();

                    return tokens.veilOf(palette.base, if (self.active == index) palette.sunken else palette.base);
                }

                fn aim(self: *Self, pointer: ui.input.Pointer) bool {
                    if (pointer.phase == .down) self.active = index;

                    return false;
                }

                // A list that opens under a pointer at rest keeps what the
                // keys chose, so entering a row is not enough.
                fn hover(self: *Self, over: ui.input.Hover) void {
                    switch (over.phase) {
                        .enter => {},
                        .leave => if (self.active == index) {
                            self.active = null;
                        },
                        .move => self.active = index,
                    }
                }
            };
        }

        fn Each(comptime Of: fn (comptime usize) type) type {
            var types: [options.len]type = undefined;
            for (0..options.len) |index|
                types[index] = Of(index);

            return @Tuple(&types);
        }

        fn each(comptime Of: fn (comptime usize) type) Each(Of) {
            var result: Each(Of) = undefined;
            for (0..options.len) |index|
                result[index] = .{};

            return result;
        }

        fn chosenOf(owner: *const Target.Owner) ?usize {
            const current = Target.get(owner);
            for (values, 0..) |value, index|
                if (std.meta.eql(current, value)) return index;

            return null;
        }

        fn show(self: *Self, owner: *const Target.Owner) void {
            self.open = true;
            self.active = chosenOf(owner);
        }

        fn tap(self: *Self, owner: *Target.Owner) bool {
            if (!self.open) {
                self.show(owner);

                return true;
            }

            self.open = false;
            const active = self.active orelse return true;
            if (active == chosenOf(owner)) return true;

            Target.set(owner, values[active]);

            return false;
        }

        fn press(
            self: *Self,
            key: ui.input.KeyPress,
            owner: *const Target.Owner,
            disabling: *const Disabled,
        ) bool {
            if (key.phase == .up or disabling.on) return false;

            if (!self.open) {
                if (key.key != .arrow_down and key.key != .arrow_up) return false;

                self.show(owner);

                return true;
            }

            const last = options.len - 1;
            switch (key.key) {
                .arrow_down => self.active = if (self.active) |active| @min(active + 1, last) else 0,
                .arrow_up => self.active = if (self.active) |active| active -| 1 else last,
                .home => self.active = 0,
                .end => self.active = last,
                .escape => self.open = false,
                .tab => {
                    self.open = false;

                    return false;
                },
                else => return false,
            }

            return true;
        }

        fn dismiss(self: *Self, pointer: ui.input.Pointer) bool {
            if (pointer.phase == .down) self.open = false;

            return true;
        }

        fn isOpen(self: *const Self) bool {
            return self.open;
        }

        fn opacityOf(self: *const Self) f32 {
            return if (self.open) 1 else 0;
        }

        fn scaleOf(self: *const Self) f32 {
            return if (self.open) 1 else hidden_scale;
        }

        fn surfaceOf(theme: *const Theme) Color {
            return theme.palette().base;
        }

        fn edgeOf(theme: *const Theme) Border {
            return tokens.outline(theme.palette());
        }
    };
}

pub fn combobox(comptime options: anytype) Combobox(options, void, part.nothing, part.never, natural_width) {
    return .{};
}
