const std = @import("std");
const cli = @import("cli.zig");
const Context = @import("context.zig").Context;

const add = @import("commands/add.zig");
const remove = @import("commands/remove.zig");
const delete_cmd = @import("commands/delete.zig");
const update = @import("commands/update.zig");
const list = @import("commands/list.zig");
const where_cmd = @import("commands/where.zig");
const rebuild = @import("commands/rebuild.zig");
const uninstall = @import("commands/uninstall.zig");
const self_update = @import("commands/self_update.zig");

pub fn main(init: std.process.Init) !u8 {
    var arena = std.heap.ArenaAllocator.init(init.gpa);
    defer arena.deinit();
    const alloc = arena.allocator();

    const command = cli.parse(init, alloc) catch |err| {
        try printError(init.io, err);
        try cli.printUsage(init.io);
        return 1;
    };

    switch (command) {
        .help => {
            try cli.printUsage(init.io);
            return 0;
        },
        .version => {
            try cli.printVersion(init.io);
            return 0;
        },
        .self => |sub| {
            self_update.run(alloc, init.io, init.minimal.environ, sub) catch |err| {
                try printError(init.io, err);
                return 1;
            };
            return 0;
        },
        else => {},
    }

    var ctx = Context.init(alloc, init.io, init.minimal.environ) catch |err| {
        try printError(init.io, err);
        return 1;
    };

    (switch (command) {
        .help => unreachable,
        .version => unreachable,
        .self => unreachable,
        .add => |spec| add.run(&ctx, spec),
        .remove => |target| remove.run(&ctx, target),
        .delete => |selector| delete_cmd.run(&ctx, selector),
        .update => |selector| update.run(&ctx, selector),
        .list => list.run(&ctx),
        .where => |query| where_cmd.run(&ctx, query),
        .rebuild => rebuild.run(&ctx),
        .uninstall => uninstall.run(&ctx),
    }) catch |err| {
        try printError(init.io, err);
        return 1;
    };

    return 0;
}

fn printError(io: std.Io, err: anyerror) !void {
    var buf: [512]u8 = undefined;
    const msg = if (describeError(err)) |text|
        std.fmt.bufPrint(&buf, "error: {s} ({s})\n", .{ text, @errorName(err) }) catch "error\n"
    else
        std.fmt.bufPrint(&buf, "error: {s}\n", .{@errorName(err)}) catch "error\n";
    try std.Io.File.writeStreamingAll(.stderr(), io, msg);
}

fn describeError(err: anyerror) ?[]const u8 {
    return switch (err) {
        error.SourceNotFound => "skill source not found",
        error.PluginCliNotFound => "required agent CLI is not installed",
        error.PluginCommandFailed => "agent plugin command failed; see its output above",
        error.GitNotFound => "git is not installed or not on PATH",
        error.GitFailed => "git command failed; see its output above",
        error.UnsupportedSkillLayout => "no SKILL.md found (expected at the root, in skills/, or in .agents/skills/)",
        error.SkillNotFound => "no installed skill matches",
        error.LinkConflict => "an agent skill directory already has a different file or link with that name",
        error.LinkCreateFailed => "could not create the skill link",
        error.InvalidSpec => "invalid source; expected @owner/repo[/path], <source>@owner/repo[/path], an alias, or a local path",
        error.UnknownSource => "unknown source label; add it to $SKILL_HOME/config.toml",
        error.InvalidConfig => "invalid config.toml",
        error.UnknownAgent => "unknown agent id",
        error.InvalidAgentSelection => "invalid agent selection",
        error.FileNotFound => "a required file or directory was not found",
        error.AccessDenied, error.PermissionDenied => "permission denied",
        else => null,
    };
}

test {
    _ = @import("core/agents.zig");
    _ = @import("core/config.zig");
    _ = @import("core/source_spec.zig");
    _ = @import("core/paths.zig");
    _ = @import("core/manifest.zig");
}
