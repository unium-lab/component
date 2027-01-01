const ui = @import("ui");
const Border = ui.gfx.Border;
const Color = ui.gfx.Color;

const disabled = @import("disabled.zig");
const Disabled = disabled.Disabled;
const tokens = @import("../design/tokens.zig");
const ring = tokens.ring;
const Theme = tokens.Theme;

pub fn nothing() void {
    // A part without .on still takes the tap.
}

pub fn never() bool {
    return false;
}

pub fn part(
    comptime given: anytype,
    comptime inkOf: anytype,
    content: anytype,
) @TypeOf(ui.provide(disabled.Disabling(given).ask, ui.provide(inkOf, content))) {
    return ui.provide(disabled.Disabling(given).ask, ui.provide(inkOf, content));
}

pub fn face(
    content: anytype,
    comptime fillOf: anytype,
    radius: f32,
) @TypeOf(content.bg(filled(fillOf, radius)).bg(ringed(radius))) {
    return content
        .bg(filled(fillOf, radius))
        .bg(ringed(radius));
}

pub fn outlined(
    content: anytype,
    comptime fillOf: anytype,
    comptime edgeOf: anytype,
    radius: f32,
) @TypeOf(content.bg(filled(fillOf, radius).stroke(ui.animate(edgeOf, tokens.motion))).bg(ringed(radius))) {
    return content
        .bg(filled(fillOf, radius).stroke(ui.animate(edgeOf, tokens.motion)))
        .bg(ringed(radius));
}

pub fn filled(
    comptime fillOf: anytype,
    radius: f32,
) @TypeOf(ui.shape(.rectangle).fill(ui.animate(fillOf, tokens.motion)).radius(radius)) {
    return ui.shape(.rectangle)
        .fill(ui.animate(fillOf, tokens.motion))
        .radius(radius);
}

pub fn ringed(radius: f32) @TypeOf(ui.shape(.rectangle).stroke(ui.animate(ringOf, tokens.motion)).padding(0)) {
    const out = ring.width + ring.offset;

    return ui.shape(.rectangle)
        .fill(Color.transparent)
        .stroke(ui.animate(ringOf, tokens.motion))
        .radius(radius + out)
        .padding(-out);
}

fn ringOf(disabling: *const Disabled, theme: *const Theme, touch: *const ui.Interaction) Border {
    const accent = theme.palette().accent;
    const shown = touch.focus_visible and !disabling.on;

    return .{
        .width = ring.width,
        .color = if (shown) accent else accent.alpha(0),
    };
}

fn isPressed(disabling: *const Disabled, touch: *const ui.Interaction) bool {
    return touch.pressed and !disabling.on;
}

pub fn insetOf(disabling: *const Disabled, touch: *const ui.Interaction) ui.Scale {
    return .{ .inset = if (isPressed(disabling, touch)) tokens.press.inset else 0 };
}

pub fn shrinkOf(disabling: *const Disabled, touch: *const ui.Interaction) ui.Scale {
    return .{ .by = if (isPressed(disabling, touch)) tokens.press.by else 1 };
}

// A tap that a handler does not take goes on to the next one, so this one
// keeps it from the handlers of a disabled part.
pub fn guard(disabling: *const Disabled) bool {
    return disabling.on;
}

pub fn accentOf(disabling: *const Disabled, theme: *const Theme) Color {
    const palette = theme.palette();

    return if (disabling.on) palette.disabled else palette.accent;
}

pub fn sunkenOf(theme: *const Theme) Color {
    return theme.palette().sunken;
}

pub fn outlineOf(theme: *const Theme) Border {
    return tokens.outline(theme.palette());
}

pub fn Switched(Target: type) type {
    return struct {
        pub fn fillOf(disabling: *const Disabled, owner: *const Target.Owner, theme: *const Theme) Color {
            return if (Target.get(owner)) accentOf(disabling, theme) else sunkenOf(theme);
        }

        pub fn edgeOf(owner: *const Target.Owner, theme: *const Theme) Border {
            return .{
                .width = if (Target.get(owner)) 0 else tokens.line,
                .color = theme.palette().divider,
            };
        }

        pub fn flip(owner: *Target.Owner) bool {
            Target.set(owner, !Target.get(owner));

            return false;
        }
    };
}
