const std = @import("std");

pub fn build(builder: *std.Build) void {
    const target = builder.standardTargetOptions(.{});
    const optimize = builder.standardOptimizeOption(.{});

    const ui = builder.dependency("ui", .{
        .target = target,
        .optimize = optimize,
    });

    const module = builder.addModule("component", .{
        .root_source_file = builder.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{
                .name = "ui",
                .module = ui.module("ui"),
            },
        },
    });

    // An application loads the fonts through this path.
    builder.addNamedLazyPath("assets", builder.path("assets"));

    const part_tests = builder.createModule(.{
        .root_source_file = builder.path("test/tests.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{
            .{
                .name = "component",
                .module = module,
            },
        },
    });

    const test_step = builder.step("test", "Run all tests");
    for ([_]*std.Build.Module{ module, part_tests }) |root_module| {
        const tests = builder.addTest(.{ .root_module = root_module });
        test_step.dependOn(&builder.addRunArtifact(tests).step);
    }

    if (!builder.isRoot()) return;
    const zlinter = builder.lazyImport(@This(), "zlinter") orelse return;

    const lint_step = builder.step("lint", "Run linter");
    lint_step.dependOn(step: {
        var linter = zlinter.builder(builder, .{});
        linter.addPaths(.{
            .include_dirs = &.{
                builder.path("src"),
                builder.path("test"),
            },
            .include_files = &.{
                builder.path("build.zig"),
                builder.path("build.zig.zon"),
            },
        });
        inline for (std.enums.values(zlinter.BuiltinLintRule)) |rule| {
            if (rule == .declaration_naming) {
                linter.addRule(.{ .builtin = rule }, .{
                    .decl_name_min_len = .off,
                });
            } else if (rule == .field_naming) {
                linter.addRule(.{ .builtin = rule }, .{
                    .error_field_min_len = .off,
                    .enum_field_min_len = .off,
                    .struct_field_min_len = .off,
                    .union_field_min_len = .off,
                });
            } else if (rule == .require_braces) {
                linter.addRule(.{ .builtin = rule }, .{
                    .if_statement = .off,
                    .for_statement = .off,
                    .catch_statement = .off,
                });
            } else if (rule == .require_doc_comment) {
                linter.addRule(.{ .builtin = rule }, .{
                    .public_severity = .off,
                });
            } else {
                linter.addRule(.{ .builtin = rule }, .{});
            }
        }

        break :step linter.build();
    });
}
