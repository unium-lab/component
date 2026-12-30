fn At(Holder: type, comptime name: []const u8) type {
    return struct {
        pub const Owner: type = Holder;
        pub const Value: type = @FieldType(Holder, name);

        pub fn get(owner: *const Owner) Value {
            return @field(owner, name);
        }

        pub fn set(owner: *Owner, value: Value) void {
            @field(owner, name) = value;
        }

        pub fn of(owner: anytype) @TypeOf(&@field(owner, name)) {
            return &@field(owner, name);
        }
    };
}

pub fn at(Holder: type, comptime name: []const u8) At(Holder, name) {
    return .{};
}
