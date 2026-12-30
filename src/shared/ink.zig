const ui = @import("ui");
const Color = ui.gfx.Color;

const Disabled = @import("disabled.zig").Disabled;
const Theme = @import("../design/tokens.zig").Theme;

pub const Ink = struct {
    color: Color,
};

pub fn plain(theme: *const Theme) Ink {
    return .{ .color = theme.palette().text };
}

pub fn dimmed(disabling: *const Disabled, theme: *const Theme) Ink {
    const palette = theme.palette();

    return .{ .color = if (disabling.on) palette.disabled else palette.text };
}

pub fn themed(
    comptime themeOf: anytype,
    content: anytype,
) @TypeOf(ui.provide(themeOf, ui.provide(plain, content))) {
    return ui.provide(themeOf, ui.provide(plain, content));
}
