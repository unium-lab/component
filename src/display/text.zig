const ui = @import("ui");
const Color = ui.gfx.Color;

const Ink = @import("../shared/ink.zig").Ink;
const tokens = @import("../design/tokens.zig");
const fonts = tokens.fonts;
const Role = tokens.Role;
const Theme = tokens.Theme;
const Tone = tokens.Tone;

pub fn inkOf(ink: *const Ink) Color {
    return ink.color;
}

fn In(comptime role: Role) type {
    return struct {
        fn make(content: anytype) @TypeOf(ui.text(content).color(ui.animate(inkOf, tokens.motion))) {
            return ui.text(content)
                .size(role.size())
                .lineHeight(role.lineHeight())
                .letterSpacing(tokens.tracking * role.size())
                .font(fonts.of(role.weight()))
                .fallback(fonts.fallback(role.weight()))
                .color(ui.animate(inkOf, tokens.motion));
        }
    };
}

pub const display = In(.display).make;
pub const title = In(.title).make;
pub const h1 = In(.h1).make;
pub const h2 = In(.h2).make;
pub const h3 = In(.h3).make;
pub const text = In(.body).make;
pub const caption = In(.caption).make;
pub const tiny = In(.tiny).make;

pub fn bold(view: anytype) @TypeOf(view) {
    var next = view.font(fonts.bold);
    next.values.fallback = @splat(null);

    return next.fallback(fonts.bold_fallback);
}

fn Toned(comptime chosen: Tone) type {
    return struct {
        fn color(theme: *const Theme) Color {
            return chosen.color(theme.palette());
        }
    };
}

pub fn tone(comptime chosen: Tone) @TypeOf(ui.animate(Toned(chosen).color, tokens.motion)) {
    return ui.animate(Toned(chosen).color, tokens.motion);
}
