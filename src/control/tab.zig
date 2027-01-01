const std = @import("std");
const ui = @import("ui");
const Color = ui.gfx.Color;
const Motion = ui.motion.Motion;

const choice_zig = @import("../shared/choice.zig");
const Option = choice_zig.Option;
const disabled_zig = @import("../shared/disabled.zig");
const Disabled = disabled_zig.Disabled;
const Disabling = disabled_zig.Disabling;
const ghostButton = @import("button.zig").ghostButton;
const icon = @import("../display/icon.zig").icon;
const Ink = @import("../shared/ink.zig").Ink;
const part = @import("../shared/part.zig");
const then = @import("../shared/then.zig");
const tokens = @import("../design/tokens.zig");
const space = tokens.space;
const Theme = tokens.Theme;

const tab_width: f32 = 160;
const gap = space.s;
const pitch = tab_width + gap;
const inset = space.m;
// A piece of the next tab stays in view, so that a click can go on to it. The
// button at the end of a tab does not count as such.
const peek = space.xxl;

const close = struct {
    const size: tokens.ButtonSize = .s;
    const glyph: f32 = 12;
    const margin = (tokens.button_height - size.height) / 2;
    const covering = true;
};

// A press on the button of a tab is not one on the tab, so the two are components
// of their own. The pointer is on the tab in both cases.
const Hover = struct {
    on: bool,
};

fn hoverOf(touch: *const ui.Interaction) Hover {
    return .{ .on = touch.hovered };
}

fn isReached(touch: *const ui.Interaction) bool {
    return touch.focus_visible;
}

// Nobody sees the mark. It hears of its size when it arrives, and so tells that
// its tab is to be in view.
fn Mark(comptime condition: anytype, comptime reveal: anytype) type {
    return struct {
        const view = ui.when(condition, ui.shape(.rectangle)
            .fill(Color.transparent)
            .onSize(reveal));
    };
}

pub fn tab(comptime body: anytype) Option(body, {}, "a tab goes in tabs") {
    return .{};
}

fn Tabs(
    comptime given: anytype,
    Target: type,
    comptime action: anytype,
    comptime disabled: anytype,
    comptime closing: anytype,
) type {
    return struct {
        room: f32 = 0,
        offset: f32 = 0,
        direct: bool = false,
        picked: bool = false,

        const Self = @This();
        const choice = choice_zig.Choice(Self, given, Target);
        const Options = choice.Options;
        const is_listed = @TypeOf(given) == type;
        const is_closable = @TypeOf(closing) != void;
        const tail: f32 = if (is_closable) close.size.height + close.margin * 2 else 0;

        const row = if (is_listed)
            ui.list(Options.all, Item(Options.content).of)
                .key(Options.valueOf)
                .tile(tab_width)
                .gap(gap)
                .frame(sizeOf)
        else
            ui.row(choice.each(itemAt)).gap(gap);

        // A row does not limit the width of what is in it, so the inner one is as
        // wide as its tabs, however little room there is.
        const viewport = ui.row(.{row
            .padding(gap)
            .bg(ui.when(hasTabs, Ground{}))
            .onSize(settle)
            .offset(ui.animate(placeOf, paceOf))})
            .clip(0)
            .onSize(fit)
            .onWheel(turn);

        const strip = ui.column(.{
            viewport,
            ui.shape(.rectangle)
                .fill(ui.animate(lineOf, tokens.motion))
                .frame(.{ .height = tokens.line }),
        })
            .cross(.stretch);

        pub const view = if (Target == void)
            @compileError("tabs need .bind")
        else
            ui.provide(Disabling(disabled).ask, strip);

        pub fn bind(_: Self, comptime to: anytype) Tabs(given, @TypeOf(to), action, disabled, closing) {
            return .{};
        }

        pub fn on(_: Self, comptime to: anytype) Tabs(given, Target, to, disabled, closing) {
            return .{};
        }

        pub fn disable(_: Self, comptime to: anytype) Tabs(given, Target, action, to, closing) {
            return .{};
        }

        /// Puts a button on every tab that runs `to`. The tab stays until its
        /// element is gone, and the app says which one is chosen after it.
        pub fn onClose(_: Self, comptime to: anytype) Tabs(given, Target, action, disabled, to) {
            if (!is_listed) @compileError("only tabs from tabsOf can be closed");

            return .{};
        }

        // The buttons on the tabs take the focus as well, so the one of the tabs as
        // a whole is on a view behind them.
        const Ground: type = struct {
            const ring = part.ringed(tokens.radius.l)
                .frame(.{
                    .width = tab_width,
                    .height = tokens.button_height,
                })
                .offset(ringPlaceOf);

            pub const view = ui.stack(.{ring})
                .alignment(.left)
                .bg(Mark(isReached, reveal).view)
                .onTap(then.Then(Self, ui.input.Tap, Target.Owner, pick, action).run)
                .onKey(then.Then(Self, ui.input.KeyPress, Target.Owner, choice.press, action).run);

            fn ringPlaceOf(owner: *const Target.Owner) ui.Point {
                return .{ .x = leftOf(choice.chosenOf(owner) orelse 0) };
            }

            fn reveal(self: *Self, _: ui.Extent, owner: *const Target.Owner) void {
                self.show(owner, choice.chosenOf(owner) orelse 0);
            }
        };

        fn itemAt(comptime index: usize) Item(@TypeOf(given[index]).content) {
            return .of(&Options.values[index]);
        }

        fn Item(comptime content: anytype) type {
            return struct {
                value: Target.Value,

                const One = @This();

                const Bar: type = struct {
                    const right = @max(inset, tail);

                    pub const view = ui.provide(inkOf, ui.row(content)
                        .gap(space.s)
                        .cross(.center)
                        .frame(.{
                            .width = tab_width - inset - right,
                            .height = tokens.button_height,
                            .alignment = if (is_closable) .left else .center,
                        })
                        .clip(0)
                        .padding(ui.Insets{
                            .left = inset,
                            .right = right,
                        })
                        .bg(part.filled(fillOf, tokens.radius.l)
                            .stroke(ui.animate(part.outlineOf, tokens.motion)))
                        .scale(ui.animate(part.insetOf, tokens.spring)));
                };

                const button = ghostButton(.{icon(.close)
                    .size(close.glyph)
                    .lineHeight(close.glyph)
                    .color(ui.animate(colorOf, tokens.motion))})
                    .size(close.size)
                    .disable(part.guard)
                    .on(closing);

                const layers = if (is_closable) .{
                    Bar{},
                    ui.row(.{button})
                        .onPointer(shield)
                        .cover(close.covering)
                        .padding(ui.Insets{ .right = close.margin }),
                } else .{Bar{}};

                const shown = ui.provide(hoverOf, ui.stack(layers)
                    .alignment(.right)
                    .bg(Mark(isChosen, reveal).view)
                    .bg(Mark(isReached, reveal).view));

                pub const view = if (is_listed) ui.provide(elementOf, shown) else shown;

                fn of(element: *const Options.Element) One {
                    return .{ .value = Options.valueOf(element) };
                }

                // The element before may point to what the app has freed since. With a
                // context, ui does not compare the two.
                fn elementOf(self: *const One, owner: *const Target.Owner, _: ui.Context) Options.Element {
                    return Options.all(owner)[choice.indexOf(owner, self.value).?];
                }

                fn reveal(self: *const One, whole: *Self, _: ui.Extent, owner: *const Target.Owner) void {
                    whole.show(owner, choice.indexOf(owner, self.value) orelse return);
                }

                fn isChosen(self: *const One, owner: *const Target.Owner) bool {
                    return ui.motion.same(Target.Value, Target.get(owner), self.value);
                }

                fn colorOf(
                    self: *const One,
                    disabling: *const Disabled,
                    owner: *const Target.Owner,
                    theme: *const Theme,
                ) Color {
                    const palette = theme.palette();
                    if (disabling.on) return palette.disabled;

                    return if (self.isChosen(owner)) palette.text else palette.subtle;
                }

                fn inkOf(
                    self: *const One,
                    disabling: *const Disabled,
                    owner: *const Target.Owner,
                    theme: *const Theme,
                ) Ink {
                    return .{ .color = self.colorOf(disabling, owner, theme) };
                }

                fn fillOf(
                    self: *const One,
                    disabling: *const Disabled,
                    hover: *const Hover,
                    owner: *const Target.Owner,
                    theme: *const Theme,
                ) Color {
                    const palette = theme.palette();
                    if (self.isChosen(owner)) return palette.sunken;

                    return if (hover.on and !disabling.on) palette.surface else palette.surface.alpha(0);
                }
            };
        }

        // As wide as the tabs, so that the list puts them all on one line.
        fn sizeOf(owner: *const Target.Owner) ui.modifiers.FrameSize {
            return .{
                .width = @max(0, leftOf(Options.all(owner).len) - gap * 2),
                .height = tokens.button_height,
            };
        }

        fn hasTabs(owner: *const Target.Owner) bool {
            return Options.all(owner).len > 0;
        }

        fn leftOf(index: usize) f32 {
            return gap + pitch * @as(f32, @floatFromInt(index));
        }

        fn endOf(self: *const Self, owner: *const Target.Owner) f32 {
            return @max(0, leftOf(Options.all(owner).len) - self.room);
        }

        fn fit(self: *Self, size: ui.Extent, owner: *const Target.Owner) void {
            self.room = size.width;
            self.offset = if (choice.chosenOf(owner)) |index|
                self.offsetFor(owner, index)
            else
                @min(self.offset, self.endOf(owner));
            self.direct = true;
        }

        // Closing a tab moves the others at once, so that the button of the next one
        // comes under the pointer.
        fn settle(self: *Self, _: ui.Extent, owner: *const Target.Owner) void {
            self.picked = false;

            const end = self.endOf(owner);
            if (self.offset <= end) return;

            self.offset = end;
            self.direct = true;
        }

        fn show(self: *Self, owner: *const Target.Owner, index: usize) void {
            const offset = self.offsetFor(owner, index);
            if (offset == self.offset) return;

            self.offset = offset;
            self.direct = false;
        }

        fn offsetFor(self: *const Self, owner: *const Target.Owner, index: usize) f32 {
            const left = leftOf(index);
            const beside = @min(peek + tail, (self.room - tab_width) / 2);
            const least = left + tab_width + beside - self.room;

            return std.math.clamp(@min(left - beside, @max(self.offset, least)), 0, self.endOf(owner));
        }

        fn turn(self: *Self, wheel: ui.input.Wheel, owner: *const Target.Owner) bool {
            if (wheel.modifiers.ctrl) return false;

            const turned = if (@abs(wheel.x) > @abs(wheel.y)) wheel.x else -wheel.y;
            const step: f32 = if (wheel.lines) pitch else 1;
            const offset = std.math.clamp(self.offset + turned * step, 0, self.endOf(owner));
            if (offset == self.offset) return false;

            self.offset = offset;
            self.direct = !wheel.lines;

            return true;
        }

        fn pick(
            self: *Self,
            tap: ui.input.Tap,
            owner: *Target.Owner,
            disabling: *const Disabled,
        ) then.Outcome {
            self.picked = true;

            return choice.pick(self, tap, owner, disabling);
        }

        // The first click of a double click may bring a button under the pointer. The
        // second one is not meant for it.
        fn shield(self: *const Self, pointer: ui.input.Pointer) bool {
            return self.picked and pointer.phase == .down and pointer.clicks > 1;
        }

        pub fn indexAt(_: *const Self, x: f32) usize {
            return @trunc(@max(0, (x - gap / 2) / pitch));
        }

        // Tabs that begin between two pixels would have blurred outlines.
        fn placeOf(self: *const Self) ui.Point {
            return .{ .x = -@floor(self.offset) };
        }

        fn paceOf(self: *const Self) Motion {
            return if (self.direct) .instant else tokens.motion;
        }

        fn lineOf(theme: *const Theme) Color {
            return theme.palette().divider;
        }
    };
}

/// Tabs that are there from the start and stay.
pub fn tabs(comptime given: anytype) Tabs(given, void, part.nothing, part.never, {}) {
    return .{};
}

/// One tab for each element of the slice that `source` returns. Text in the value
/// of a tab has to stay where it is as long as the tab is there.
pub fn tabsOf(
    comptime source: anytype,
    comptime each: anytype,
) Tabs(choice_zig.Listed(source, each), void, part.nothing, part.never, {}) {
    return .{};
}
