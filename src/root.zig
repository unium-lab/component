const std = @import("std");
pub const ui = @import("ui");

const ink = @import("shared/ink.zig");
pub const Ink = ink.Ink;
pub const themed = ink.themed;
const text_zig = @import("display/text.zig");
pub const bold = text_zig.bold;
pub const caption = text_zig.caption;
pub const display = text_zig.display;
pub const h1 = text_zig.h1;
pub const h2 = text_zig.h2;
pub const h3 = text_zig.h3;
pub const text = text_zig.text;
pub const tiny = text_zig.tiny;
pub const title = text_zig.title;
pub const tone = text_zig.tone;
pub const tokens = @import("design/tokens.zig");
pub const fonts = tokens.fonts;
pub const radius = tokens.radius;
pub const scales = tokens.scales;
pub const space = tokens.space;
pub const Theme = tokens.Theme;
pub const Tone = tokens.Tone;

test {
    std.testing.refAllDecls(@This());
}
