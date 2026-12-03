const std = @import("std");
const build_config = @import("../../../build_config.zig");
const assert = @import("../../../quirks.zig").inlineAssert;
const adw = @import("adw");
const gdk = @import("gdk");
const gio = @import("gio");
const glib = @import("glib");
const gobject = @import("gobject");
const gtk = @import("gtk");

const i18n = @import("../../../os/main.zig").i18n;
const apprt = @import("../../../apprt.zig");
const configpkg = @import("../../../config.zig");
const TitlebarStyle = configpkg.Config.GtkTitlebarStyle;
const input = @import("../../../input.zig");
const CoreSurface = @import("../../../Surface.zig");
const ext = @import("../ext.zig");
const gtk_version = @import("../gtk_version.zig");
const gresource = @import("../build/gresource.zig");
const winprotopkg = @import("../winproto.zig");
const Common = @import("../class.zig").Common;
const Config = @import("config.zig").Config;
const Application = @import("application.zig").Application;
const CloseConfirmationDialog = @import("close_confirmation_dialog.zig").CloseConfirmationDialog;
const SplitTree = @import("split_tree.zig").SplitTree;
const Surface = @import("surface.zig").Surface;
const Tab = @import("tab.zig").Tab;
const DebugWarning = @import("debug_warning.zig").DebugWarning;
const CommandPalette = @import("command_palette.zig").CommandPalette;
const TitleDialog = @import("title_dialog.zig").TitleDialog;
const WeakRef = @import("../weak_ref.zig").WeakRef;
const TabColorDialog = @import("tab_color_dialog.zig").TabColorDialog;
const Overrides = @import("Overrides.zig");
const tab_link = @import("../tab_link.zig");

const log = std.log.scoped(.gtk_ghostty_window);

pub const Window = extern struct {
    const Self = @This();
    parent_instance: Parent,
    pub const Parent = adw.ApplicationWindow;
    pub const getGObjectType = gobject.ext.defineClass(Self, .{
        .name = "GhosttyWindow",
        .instanceInit = &init,
        .classInit = &Class.init,
        .parent_class = &Class.parent,
        .private = .{ .Type = Private, .offset = &Private.offset },
    });

    pub const properties = struct {
        /// The active surface is the focus that should be receiving all
        /// surface-targeted actions. This is usually the focused surface,
        /// but may also not be focused if the user has selected a non-surface
        /// widget.
        pub const @"active-surface" = struct {
            pub const name = "active-surface";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                ?*Surface,
                .{
                    .accessor = gobject.ext.typedAccessor(
                        Self,
                        ?*Surface,
                        .{
                            .getter = Self.getActiveSurface,
                        },
                    ),
                },
            );
        };

        pub const config = struct {
            pub const name = "config";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                ?*Config,
                .{
                    .accessor = C.privateObjFieldAccessor("config"),
                },
            );
        };

        pub const debug = struct {
            pub const name = "debug";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                bool,
                .{
                    .default = build_config.is_debug,
                    .accessor = gobject.ext.typedAccessor(Self, bool, .{
                        .getter = struct {
                            pub fn getter(_: *Self) bool {
                                return build_config.is_debug;
                            }
                        }.getter,
                    }),
                },
            );
        };

        pub const @"titlebar-style" = struct {
            pub const name = "titlebar-style";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                TitlebarStyle,
                .{
                    .default = .native,
                    .accessor = gobject.ext.typedAccessor(
                        Self,
                        TitlebarStyle,
                        .{
                            .getter = Self.getTitlebarStyle,
                        },
                    ),
                },
            );
        };

        pub const @"headerbar-visible" = struct {
            pub const name = "headerbar-visible";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                bool,
                .{
                    .default = true,
                    .accessor = gobject.ext.typedAccessor(Self, bool, .{
                        .getter = Self.getHeaderbarVisible,
                    }),
                },
            );
        };

        /// The name the user gave this window. Purely a user-assigned label,
        /// exactly like a tab's project: nothing derives it and nothing else
        /// depends on it.
        pub const @"window-name" = struct {
            pub const name = "window-name";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                ?[:0]const u8,
                .{
                    .default = null,
                    .accessor = C.privateStringFieldAccessor("window_name"),
                },
            );
        };

        /// The selected tab's title, written here by the tab binding group.
        /// Not meant for anyone outside this class; it exists so that the
        /// window title can be composed from it and the window name.
        pub const @"tab-title" = struct {
            pub const name = "tab-title";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                ?[:0]const u8,
                .{
                    .default = null,
                    .accessor = C.privateStringFieldAccessor("tab_title"),
                },
            );
        };

        pub const @"quick-terminal" = struct {
            pub const name = "quick-terminal";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                bool,
                .{
                    .default = true,
                    .accessor = gobject.ext.privateFieldAccessor(
                        Self,
                        Private,
                        &Private.offset,
                        "quick_terminal",
                    ),
                },
            );
        };

        pub const @"tabs-autohide" = struct {
            pub const name = "tabs-autohide";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                bool,
                .{
                    .default = true,
                    .accessor = gobject.ext.typedAccessor(Self, bool, .{
                        .getter = Self.getTabsAutohide,
                    }),
                },
            );
        };

        pub const @"tabs-inverted" = struct {
            pub const name = "tabs-inverted";
            const impl = gobject.ext.defineProperty(name, Self, bool, .{
                .default = false,
                .accessor = gobject.ext.typedAccessor(
                    Self,
                    bool,
                    .{
                        .getter = Self.getTabsInverted,
                    },
                ),
            });
        };

        pub const @"tabs-wide" = struct {
            pub const name = "tabs-wide";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                bool,
                .{
                    .default = true,
                    .accessor = gobject.ext.typedAccessor(Self, bool, .{
                        .getter = Self.getTabsWide,
                    }),
                },
            );
        };

        pub const @"tabs-visible" = struct {
            pub const name = "tabs-visible";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                bool,
                .{
                    .default = true,
                    .accessor = gobject.ext.typedAccessor(Self, bool, .{
                        .getter = Self.getTabsVisible,
                    }),
                },
            );
        };

        pub const @"toolbar-style" = struct {
            pub const name = "toolbar-style";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                adw.ToolbarStyle,
                .{
                    .default = .raised,
                    .accessor = gobject.ext.typedAccessor(
                        Self,
                        adw.ToolbarStyle,
                        .{
                            .getter = Self.getToolbarStyle,
                        },
                    ),
                },
            );
        };

        pub const @"title-override" = struct {
            pub const name = "title-override";
            const impl = gobject.ext.defineProperty(
                name,
                Self,
                ?[:0]const u8,
                .{
                    .default = null,
                    .accessor = C.privateStringFieldAccessor("title_override"),
                },
            );
        };
    };

    const Private = struct {
        /// Whether this window is a quick terminal. If it is then it
        /// behaves slightly differently under certain scenarios.
        quick_terminal: bool = false,

        /// Whether or not this window has had its opacity overridden to be
        /// fully opaque. Set by the `toggle_background_opacity` action.
        background_opaque: bool = false,

        /// Timeout source to react to this window becoming (in)active.
        handle_active_state_source: ?c_uint = null,

        /// The window decoration override. If this is not set then we'll
        /// inherit whatever the config has. This allows overriding the
        /// config on a per-window basis.
        window_decoration: ?configpkg.WindowDecoration = null,

        /// Binding group for our active tab.
        tab_bindings: *gobject.BindingGroup,

        /// The name the user gave this window, if any.
        ///
        /// A window otherwise has no identity of its own — its title is
        /// whatever the selected tab's title is — so there is nothing to say
        /// about it in the switcher and nothing to put back when a session is
        /// restored. This is that missing identity, and it is to a window what
        /// `project` is to a tab.
        window_name: ?[:0]const u8 = null,

        /// The title of the currently selected tab, which the tab binding
        /// group writes here rather than straight onto the window.
        ///
        /// It used to be bound directly to the window's own title. It has to
        /// pass through here now so that the window name can be composed in
        /// front of it; see `syncWindowTitle`.
        tab_title: ?[:0]const u8 = null,

        /// The configuration that this surface is using.
        config: ?*Config = null,

        /// State and logic for windowing protocol for a window.
        winproto: winprotopkg.Window,

        /// Kind of hacky to have this but this lets us know if we've
        /// initialized any single surface yet. We need this because we
        /// gate default size on this so that we don't resize the window
        /// after surfaces already exist.
        ///
        /// I think long term we can probably get rid of this by implementing
        /// a property or method that gets us all the surfaces in all the
        /// tabs and checking if we have zero or one that isn't initialized.
        ///
        /// For now, this logic is more similar to our legacy GTK side.
        surface_init: bool = false,

        /// True if the running program requested a resize (see
        /// resizeSurface) that toplevelComputeSize should not override.
        resize_requested: bool = false,

        /// See tabOverviewOpen for why we have this.
        tab_overview_focus_timer: ?c_uint = null,

        /// A weak reference to a command palette.
        command_palette: WeakRef(CommandPalette) = .empty,

        /// Tab page that the context menu was opened for.
        /// setup by `setup-menu`.
        context_menu_page: ?*adw.TabPage = null,

        /// The manually overridden title.
        title_override: ?[:0]const u8 = null,

        // Template bindings
        tab_overview: *adw.TabOverview,
        /// Handler id on the process-wide style manager. Disconnected in
        /// dispose; see where it is connected for why that is not optional.
        style_dark_handler: c_ulong = 0,

        tab_bar: *adw.TabBar,
        tab_view: *adw.TabView,
        toolbar: *adw.ToolbarView,
        toast_overlay: *adw.ToastOverlay,

        pub var offset: c_int = 0;
    };

    pub fn new(
        app: *Application,
        overrides: struct {
            title: ?[:0]const u8 = null,

            pub const none: @This() = .{};
        },
    ) *Self {
        // The role must be set at construction. Set on the class, it does
        // not reach the accessible, and screen readers can't find the
        // window.
        const win = gobject.ext.newInstance(Self, .{
            .application = app,
            .@"accessible-role" = gtk.AccessibleRole.window,
        });

        if (overrides.title) |title| {
            // If the overrides have a title set, we set that immediately
            // so that any applications inspecting the window states see an
            // immediate title set when the window appears, rather than waiting
            // possibly a few event loop ticks for it to sync from the surface.
            win.as(gtk.Window).setTitle(title);
        }

        return win;
    }

    fn init(self: *Self, _: *Class) callconv(.c) void {
        gtk.Widget.initTemplate(self.as(gtk.Widget));

        // If our configuration is null then we get the configuration
        // from the application.
        const priv = self.private();

        const config = config: {
            if (priv.config) |config| break :config config.get();
            const app = Application.default();
            const config = app.getConfig();
            priv.config = config;
            break :config config.get();
        };

        // We initialize our windowing protocol to none because we can't
        // actually initialize this until we get realized.
        priv.winproto = .none;

        // Add our dev CSS class if we're in debug mode.
        if (comptime build_config.is_debug) {
            self.as(gtk.Widget).addCssClass("devel");
        }

        // Setup our tab binding group. This ensures certain properties
        // are only synced from the currently active tab.
        priv.tab_bindings = gobject.BindingGroup.new();

        // Bound to our own `tab-title` rather than straight onto the window's
        // title, so that `syncWindowTitle` can put the window name in front of
        // it. Binding both this and the name to the real title would have them
        // overwrite each other.
        priv.tab_bindings.bind("title", self.as(gobject.Object), "tab-title", .{});
        _ = gobject.Object.signals.notify.connect(
            self,
            *Self,
            propTabTitle,
            self,
            .{ .detail = "tab-title" },
        );

        // Set our window icon. We can't set this in the blueprint file
        // because its dependent on the build config.
        self.as(gtk.Window).setIconName(build_config.bundle_id);

        // Initialize our actions
        self.initActionMap();

        // Start states based on config.
        if (config.maximize) self.as(gtk.Window).maximize();
        if (config.fullscreen != .false) self.as(gtk.Window).fullscreen();

        // If we have an explicit title set, we set that immediately
        // so that any applications inspecting the window states see
        // an immediate title set when the window appears, rather than
        // waiting possibly a few event loop ticks for it to sync from
        // the surface.
        if (config.title) |title| {
            self.as(gtk.Window).setTitle(title);
        }

        // We always sync our appearance at the end because loading our
        // config and such can affect our bindings which are setup initially
        // in initTemplate.
        self.syncAppearance();

        // We need to do this so that the title initializes properly,
        // I think because its a dynamic getter.
        self.as(gobject.Object).notifyByPspec(properties.@"active-surface".impl.param_spec);
    }

    /// Setup our action map.
    fn initActionMap(self: *Self) void {
        const s_variant_type = glib.ext.VariantType.newFor([:0]const u8);
        defer s_variant_type.free();

        const actions = [_]ext.actions.Action(Self){
            .init("about", actionAbout, null),
            .init("close", actionClose, null),
            .init("close-tab", actionCloseTab, s_variant_type),
            .init("new-tab", actionNewTab, null),
            .init("new-window", actionNewWindow, null),
            .init("prompt-surface-title", actionPromptSurfaceTitle, null),
            .init("prompt-tab-title", actionPromptTabTitle, null),
            .init("prompt-window-name", actionPromptWindowName, null),
            .init("prompt-context-tab-title", actionPromptContextTabTitle, null),
            .init("prompt-context-tab-color", actionPromptContextTabColor, null),
            .init("prompt-window-title", actionPromptWindowTitle, null),
            .init("prompt-context-tab-project", actionPromptContextTabProject, null),
            .init("copy-context-tab-link", actionCopyContextTabLink, null),
            .init("ring-bell", actionRingBell, null),
            .init("split-right", actionSplitRight, null),
            .init("split-left", actionSplitLeft, null),
            .init("split-up", actionSplitUp, null),
            .init("split-down", actionSplitDown, null),
            .init("copy", actionCopy, null),
            .init("paste", actionPaste, null),
            .init("reset", actionReset, null),
            .init("clear", actionClear, null),
            // TODO: accept the surface that toggled the command palette
            .init("toggle-command-palette", actionToggleCommandPalette, null),
            .init("toggle-session-search", actionToggleSessionSearch, null),
            .init("toggle-keybind-search", actionToggleKeybindSearch, null),
            .init("toggle-inspector", actionToggleInspector, null),
        };

        ext.actions.add(Self, self, &actions);
    }

    /// Winproto backend for this window.
    pub fn winproto(self: *Self) *winprotopkg.Window {
        return &self.private().winproto;
    }

    /// Create a new tab with the given parent. The tab will be inserted
    /// at the position dictated by the `window-new-tab-position` config.
    /// The new tab will be selected.
    pub fn newTab(self: *Self, parent_: ?*CoreSurface, overrides: Overrides) void {
        _ = self.newTabPage(parent_, .tab, .{
            .command = overrides.command,
            .shell_integration = overrides.shell_integration,
            .working_directory = overrides.working_directory,
            .title = overrides.title,
            .input = overrides.input,
        });
    }

    /// Create a new tab in this window with a manually set title.
    ///
    /// If the query names a project (`@project`) that some existing tab
    /// already belongs to, the new tab starts in that project's most recently
    /// used working directory. Otherwise it inherits from the active surface
    /// as a new tab normally would.
    /// The working directory that a tab named `title` would inherit from its
    /// project, or null if the title names no project or no tab belongs to it.
    ///
    /// Split out from `newTabTitled` so that the session search can show the
    /// directory a new terminal will start in before you commit to creating it.
    /// What the user typed into the switcher, taken apart.
    pub const Query = struct {
        /// What `@…` says about projects, or null if it said nothing.
        project: ?Filter = null,

        /// What `%…` says about windows, or null if it said nothing.
        window: ?Filter = null,

        /// Everything that is not a sigil token: ordinary search text.
        rest: []const u8 = "",

        /// What one sigil selects.
        ///
        /// A sigil can say two different things and a plain string can only
        /// carry one of them: `@web` names something to match, while `@ `
        /// names the *absence* of a name. Spelling the second as an empty
        /// string would be a trap — `contains(project, "")` is true of every
        /// project, so the filter would match precisely the terminals it is
        /// meant to exclude, and nothing would report the mistake. A union
        /// makes every reader choose.
        pub const Filter = union(enum) {
            /// `@name` — match names containing this. Never empty.
            named: []const u8,

            /// `@ ` — match only those that have no name at all.
            unset,

            /// The text to match against, or null when this filter asks for
            /// the absence of a name. For the several callers where "nothing
            /// to match against" and "no filter at all" amount to the same
            /// thing.
            pub fn name(self: Filter) ?[]const u8 {
                return switch (self) {
                    .named => |v| v,
                    .unset => null,
                };
            }
        };
    };

    /// Split text the user typed into the switcher into its sigil tokens and
    /// the rest.
    ///
    /// Two sigils, each introducing one token terminated by a space:
    /// `@project` narrows to a project, `%window` narrows to a named window.
    /// They may appear in either order and either may be left out, so
    /// `%left @web log` and `@web %left log` mean the same thing and both
    /// search for "log". The first token that does not begin with a sigil ends
    /// the sigil section; everything from there on is ordinary text.
    ///
    /// The separator is a space rather than the `:` this used to use, and that
    /// matters for searching as much as creating. With `project:name` there was
    /// no way to narrow towards a project while typing: `f:` had to name a
    /// project called exactly `f` before it meant anything. With a leading
    /// sigil, `@f`, `@fo` and `@foo` are all valid intermediate states, each
    /// narrowing further.
    ///
    /// It also retires a hazard rather than guarding against one. Only the
    /// first character of a token is significant, so a colon anywhere in a path
    /// or a running command cannot be mistaken for a separator.
    pub fn parseQuery(typed: []const u8) Query {
        var result: Query = .{};

        // Only the front is trimmed here. The trailing space is *significant*
        // — it is the whole difference between `@` and `@ ` — so `rest` is
        // trimmed at the end instead, once the sigils have been read.
        var remaining = std.mem.trimStart(u8, typed, " ");

        while (remaining.len > 0) {
            const sigil = remaining[0];
            if (sigil != '@' and sigil != '%') break;

            const after = remaining[1..];
            const end = std.mem.indexOfScalar(u8, after, ' ') orelse after.len;
            const token = after[0..end];

            // Three cases, and the difference between the last two is a single
            // space:
            //
            //   `@web`  a name to match.
            //   `@ `    an empty token that was deliberately ended. This
            //           selects the terminals with no project, which no name
            //           can ever select.
            //   `@`     an empty token at the end of the input, which names
            //           nothing *yet*. Filtering on it would make every row
            //           vanish the instant the sigil is typed — the worst
            //           possible moment, reading as "there is nothing here"
            //           exactly when the user has committed to narrowing and
            //           has not yet said to what. An empty query shows
            //           everything, so a bare sigil should too. Typing `@web`
            //           passes through this state and never through `@ `.
            const filter: ?Query.Filter = if (token.len > 0)
                .{ .named = token }
            else if (after.len > 0)
                .unset
            else
                null;

            if (filter) |f| switch (sigil) {
                '@' => result.project = f,
                '%' => result.window = f,
                else => unreachable,
            };

            remaining = std.mem.trimStart(u8, after[end..], " ");
        }

        // `rest` comes from `remaining` and not from the raw argument. It used
        // to be seeded with `typed` and only overwritten inside the loop, so a
        // query that began with anything other than a sigil kept its leading
        // spaces: `"  log"` was matched as the literal string `"  log"` and
        // found nothing.
        result.rest = std.mem.trimEnd(u8, remaining, " ");
        return result;
    }

    /// The name the user gave this window, or null if they have not named it.
    pub fn getWindowName(self: *Self) ?[:0]const u8 {
        return self.private().window_name;
    }

    /// Name this window, or clear the name with null or an empty string.
    pub fn setWindowName(self: *Self, name_: ?[:0]const u8) void {
        const priv = self.private();

        if (priv.window_name) |v| glib.free(@ptrCast(@constCast(v)));
        priv.window_name = null;

        if (name_) |v| {
            if (v.len > 0) priv.window_name = glib.ext.dupeZ(u8, v);
        }

        self.as(gobject.Object).notifyByPspec(
            properties.@"window-name".impl.param_spec,
        );
        self.syncWindowTitle();
    }

    fn propTabTitle(
        _: *Self,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        self.syncWindowTitle();
    }

    /// Set the real window title from the window name and the selected tab's
    /// title: `[name] tab title`, or just the tab title when unnamed.
    ///
    /// The bracketed prefix is the same shape a tab uses for its project, so
    /// the two read as one convention rather than two. It is deliberately in
    /// the window title and not in the tab bar: the tab bar is already the
    /// most crowded place in the window, and the window title is the one piece
    /// of text that belongs to the window rather than to anything inside it.
    fn syncWindowTitle(self: *Self) void {
        const priv = self.private();
        const alloc = Application.default().allocator();

        const composed = composeTitle(
            alloc,
            priv.window_name,
            priv.tab_title orelse "",
        ) catch return;
        defer if (composed) |v| alloc.free(v);

        self.as(gtk.Window).setTitle(if (composed) |v| v.ptr else null);
    }

    /// Build the window title from the window's name and the selected tab's
    /// title. Null means "we have nothing to say", and GTK falls back to its
    /// own default.
    ///
    /// Split out from `syncWindowTitle` so the composition can be tested
    /// without a window, a display, or a running application.
    fn composeTitle(
        alloc: std.mem.Allocator,
        name_: ?[]const u8,
        tab_title: []const u8,
    ) !?[:0]const u8 {
        const name = name_ orelse {
            if (tab_title.len == 0) return null;
            return try alloc.dupeSentinel(u8, tab_title, 0);
        };

        // A named window with nothing in it yet is still worth labeling, so
        // the brackets stand alone rather than being suppressed.
        if (tab_title.len == 0) {
            return try std.fmt.allocPrintSentinel(alloc, "[{s}]", .{name}, 0);
        }

        return try std.fmt.allocPrintSentinel(
            alloc,
            "[{s}] {s}",
            .{ name, tab_title },
            0,
        );
    }

    /// Ask the user to name this window, prefilled with its current name.
    pub fn promptWindowName(self: *Self) void {
        const dialog = TitleDialog.new(.window_name, self.private().window_name);
        _ = TitleDialog.signals.set.connect(
            dialog,
            *Self,
            windowNameDialogSet,
            self,
            .{},
        );
        dialog.present(self.as(gtk.Widget));
    }

    fn windowNameDialogSet(
        _: *TitleDialog,
        name: [*:0]const u8,
        self: *Self,
    ) callconv(.c) void {
        const value = std.mem.span(name);
        self.setWindowName(if (value.len > 0) value else null);
    }

    /// The project of the tab we are currently in, if it has one.
    pub fn currentProject(self: *Self) ?[:0]const u8 {
        const surface = self.getActiveSurface() orelse return null;
        const tab = ext.getAncestor(Tab, surface.as(gtk.Widget)) orelse return null;
        return tab.getProject();
    }

    pub fn projectCwd(project: []const u8) ?[:0]const u8 {
        if (project.len == 0) return null;

        // Look across every window, matching what the palette lists.
        var best: ?*Surface = null;
        var best_seq: u64 = 0;
        for (Application.default().core().surfaces.items) |rt_surface| {
            const surface = rt_surface.gobj();

            const tab = ext.getAncestor(
                Tab,
                surface.as(gtk.Widget),
            ) orelse continue;

            const other_project = tab.getProject() orelse continue;
            if (!std.mem.eql(u8, other_project, project)) continue;

            const seq = surface.getFocusSeq();
            if (best == null or seq > best_seq) {
                best = surface;
                best_seq = seq;
            }
        }

        return (best orelse return null).getPwd();
    }

    /// The directory a new tab named `title` would actually start in: the
    /// project's directory if there is one, otherwise whatever it would
    /// inherit from the terminal we are in right now.
    pub fn newTabCwdFor(self: *Self, typed: []const u8) ?[:0]const u8 {
        // An explicitly typed project wins; otherwise the new terminal joins
        // the project of the one we are in, which is what makes creating a
        // second terminal in the same project need no typing at all.
        const project: ?[]const u8 = project: {
            const typed_filter = parseQuery(typed).project orelse
                break :project self.currentProject();

            // `@ ` asks for no project *on purpose*, so there is no project
            // directory to look up and the current project must not be
            // inherited either — refusing to inherit is the point of typing it.
            break :project typed_filter.name();
        };
        if (project) |p| {
            if (projectCwd(p)) |cwd| return cwd;
        }

        const surface = self.getActiveSurface() orelse return null;
        return surface.getPwd();
    }

    /// Create a new tab with no manually set title, but belonging to the same
    /// project as the tab we are in.
    ///
    /// Inheriting the project is what makes "another terminal in this project"
    /// require no typing, and it is why assigning a project to a brand new
    /// project only has to be done once, on the first tab.
    pub fn newTabUntitled(self: *Self) void {
        const parent = if (self.getActiveSurface()) |v| v.core() else null;
        const project = self.currentProject();
        const cwd = if (project) |p| projectCwd(p) else null;

        var overrides: Overrides = .none;
        overrides.working_directory = cwd;
        const page = self.newTabPage(parent, .tab, overrides);
        if (project) |p| {
            const tab = gobject.ext.cast(Tab, page.getChild()) orelse return;
            tab.setProject(p);
        }
    }

    /// Create a tab with an explicit name and project, as chosen in the new
    /// terminal dialog. Either may be empty, meaning "none".
    ///
    /// `newTabTitled` parses one typed string; this takes the two fields
    /// already separated, so a project or a name containing a space or an `@`
    /// survives intact.
    pub fn newTabWith(self: *Self, name: []const u8, project: []const u8) void {
        const parent = if (self.getActiveSurface()) |v| v.core() else null;
        const alloc = Application.default().allocator();

        const project_z: ?[:0]const u8 = if (project.len == 0)
            null
        else
            alloc.dupeSentinel(u8, project, 0) catch null;
        defer if (project_z) |p| alloc.free(p);

        const cwd = if (project_z) |p| projectCwd(p) else null;

        var overrides: Overrides = .none;
        overrides.working_directory = cwd;
        const page = self.newTabPage(parent, .tab, overrides);
        const tab = gobject.ext.cast(Tab, page.getChild()) orelse return;

        if (project_z) |p| tab.setProject(p);
        if (name.len > 0) {
            if (alloc.dupeSentinel(u8, name, 0)) |t| {
                defer alloc.free(t);
                tab.setTitleOverride(t);
            } else |_| {}
        }
    }

    pub fn newTabTitled(self: *Self, typed: [:0]const u8) void {
        const parent = if (self.getActiveSurface()) |v| v.core() else null;

        const query = parseQuery(typed);
        const name = query.rest;

        // Three outcomes, one per shape of the `@` token:
        //
        //   `@web name`  the named project.
        //   `@ name`     no project, and do not inherit one. This is the only
        //                way to make an unprojected terminal from inside a
        //                project, since a bare name inherits.
        //   `name`       inherit from the terminal we are in, which is what
        //                makes a second terminal in a project need no typing.
        const typed_name: ?[]const u8 = if (query.project) |f| f.name() else null;
        const inherited = if (query.project == null) self.currentProject() else null;

        const alloc = Application.default().allocator();
        const project: ?[:0]const u8 = project: {
            if (inherited) |p| break :project p;
            const p = typed_name orelse break :project null;
            break :project alloc.dupeSentinel(u8, p, 0) catch null;
        };
        // Only the typed name was duplicated; the inherited one is borrowed.
        defer if (typed_name != null) {
            if (project) |p| alloc.free(p);
        };

        const cwd = if (project) |p| projectCwd(p) else null;

        var overrides: Overrides = .none;
        overrides.working_directory = cwd;
        const page = self.newTabPage(parent, .tab, overrides);
        const tab = gobject.ext.cast(Tab, page.getChild()) orelse return;

        if (project) |p| tab.setProject(p);
        if (name.len > 0) {
            if (alloc.dupeSentinel(u8, name, 0)) |t| {
                defer alloc.free(t);
                tab.setTitleOverride(t);
            } else |_| {}
        }
    }

    /// Recreate a tab from saved state.
    ///
    /// This differs from `newTabWith` in one important way: the working
    /// directory is given explicitly rather than derived from the project.
    /// When restoring we want the directory the tab was actually in, which is
    /// not necessarily the one the project's most recently used tab was in.
    ///
    /// There is deliberately no parent surface. A restored tab inherits
    /// nothing from whatever else is on screen; every value it has comes from
    /// the file.
    ///
    /// `input` is the exception to "from saved state": it is never in the
    /// file, so a tab restored at launch does not get it. It is for a tab
    /// opened from outside with a command to run (`app.open-tab`).
    ///
    /// Returns the tab so the caller can reach its surface, or null in the
    /// case that should never happen where the page holds something other
    /// than a tab.
    pub fn restoreTab(self: *Self, saved: struct {
        working_directory: ?[:0]const u8 = null,
        title: ?[:0]const u8 = null,
        project: ?[:0]const u8 = null,
        id: ?[]const u8 = null,
        input: ?[]const u8 = null,
    }) ?*Tab {
        var overrides: Overrides = .none;
        overrides.working_directory = saved.working_directory;
        overrides.input = saved.input;

        // The file's order is the order the user had. Honoring
        // `window-new-tab-position` here would rewrite it.
        const page = self.newTabPageAt(null, .tab, overrides, true);
        const tab = gobject.ext.cast(Tab, page.getChild()) orelse return null;

        if (saved.project) |p| tab.setProject(p);
        if (saved.title) |t| tab.setTitleOverride(t);
        if (saved.id) |id| tab.setTabId(id);

        return tab;
    }

    /// Copy a `gho:` link to `tab`, one of this window's tabs, to the
    /// clipboard. The link records what is needed to find the tab again (its
    /// id) and to open it again once it is closed (project, title, directory
    /// and this window's name). See `tab_link.zig`.
    pub fn copyTabLink(self: *Self, tab: *Tab) bool {
        const surface = tab.getActiveSurface() orelse return false;
        const alloc = Application.default().allocator();

        const dir: ?[]const u8 = if (surface.getPwd()) |p|
            (if (p.len > 0) p else null)
        else
            null;
        const title = tab.getTitleOverride();

        // The link text is only for reading. The user's own name for the tab
        // says the most; failing that, the directory it is in.
        const label: []const u8 = title orelse
            if (dir) |d| std.fs.path.basename(d) else "tab";

        var buf: std.Io.Writer.Allocating = .init(alloc);
        defer buf.deinit();
        tab_link.writeLink(&buf.writer, label, .{
            .id = tab.getTabId(),
            .project = tab.getProject(),
            .title = title,
            .dir = dir,
            .window = self.getWindowName(),
        }) catch return false;
        buf.writer.writeByte(0) catch return false;
        const written = buf.written();
        const text: [:0]const u8 = written[0 .. written.len - 1 :0];

        surface.setClipboard(.standard, &.{.{
            .mime = "text/plain",
            .data = text,
        }}, false);
        return true;
    }

    /// Select the tab at `index`, counting from zero. Out-of-range indices are
    /// ignored, so a state file that disagrees with what was actually restored
    /// simply leaves the first tab selected.
    pub fn selectTabIndex(self: *Self, index: usize) void {
        const tab_view = self.private().tab_view;
        const n = tab_view.getNPages();
        assert(n >= 0);
        if (index >= @as(usize, @intCast(n))) return;
        tab_view.setSelectedPage(tab_view.getNthPage(@intCast(index)));
    }

    /// The number of tabs in this window.
    pub fn getTabCount(self: *Self) usize {
        const n = self.private().tab_view.getNPages();
        assert(n >= 0);
        return @intCast(n);
    }

    /// The tab at `index`, counting from zero, or null if there is none.
    pub fn getTabAt(self: *Self, index: usize) ?*Tab {
        const tab_view = self.private().tab_view;
        const n = tab_view.getNPages();
        assert(n >= 0);
        if (index >= @as(usize, @intCast(n))) return null;
        return gobject.ext.cast(Tab, tab_view.getNthPage(@intCast(index)).getChild());
    }

    /// The index of the currently selected tab, or null if there is none.
    pub fn getSelectedTabIndex(self: *Self) ?usize {
        const tab_view = self.private().tab_view;
        const page = tab_view.getSelectedPage() orelse return null;
        const pos = tab_view.getPagePosition(page);
        if (pos < 0) return null;
        return @intCast(pos);
    }

    pub fn newTabForWindow(self: *Self, parent_: ?*CoreSurface, overrides: Overrides) void {
        _ = self.newTabPage(
            parent_,
            .window,
            .{
                .command = overrides.command,
                .shell_integration = overrides.shell_integration,
                .working_directory = overrides.working_directory,
                .title = overrides.title,
                .input = overrides.input,
            },
        );
    }

    fn newTabPage(
        self: *Self,
        parent_: ?*CoreSurface,
        context: apprt.surface.NewSurfaceContext,
        overrides: Overrides,
    ) *adw.TabPage {
        return self.newTabPageAt(parent_, context, overrides, false);
    }

    /// `newTabPage`, with one more choice. `append` puts the tab at the end of
    /// the bar regardless of what `window-new-tab-position` says. Session
    /// restore needs this: it adds tabs in the order the file lists them, and
    /// with `window-new-tab-position = current` each new tab would be inserted
    /// straight after the selected one, so a restored window would come back
    /// with its tabs in reverse.
    fn newTabPageAt(
        self: *Self,
        parent_: ?*CoreSurface,
        context: apprt.surface.NewSurfaceContext,
        overrides: Overrides,
        append: bool,
    ) *adw.TabPage {
        const priv: *Private = self.private();
        const tab_view = priv.tab_view;

        // Create our new tab object
        const tab = Tab.new(
            priv.config,
            .{
                .command = overrides.command,
                .shell_integration = overrides.shell_integration,
                .working_directory = overrides.working_directory,
                .title = overrides.title,
                .input = overrides.input,
            },
        );

        if (parent_) |p| {
            // For a new window's first tab, inherit the parent's initial size hints.
            if (context == .window) {
                surfaceInit(p.rt_surface.gobj(), self);
            }
            tab.setParentWithContext(p, context);
        }

        // Setting a parent overwrites the working directory with the parent's
        // when the config asks for inheritance, so an explicit working
        // directory has to be reapplied afterwards to win. The surface is not
        // realized yet, so this still affects where the child process starts.
        if (overrides.working_directory) |wd| {
            if (tab.getActiveSurface()) |surface| surface.setPwd(wd);
        }

        // Get the position that we should insert the new tab at.
        const config = if (priv.config) |v| v.get() else {
            // If we don't have a config we just append it at the end.
            // This should never happen.
            return tab_view.append(tab.as(gtk.Widget));
        };
        const position = if (append)
            tab_view.getNPages()
        else switch (config.@"window-new-tab-position") {
            .current => current: {
                const selected = tab_view.getSelectedPage() orelse
                    break :current tab_view.getNPages();
                const current = tab_view.getPagePosition(selected);
                break :current current + 1;
            },

            .end => tab_view.getNPages(),
        };

        // Add the page and select it
        const page = tab_view.insert(tab.as(gtk.Widget), position);
        tab_view.setSelectedPage(page);

        // Create some property bindings
        _ = tab.as(gobject.Object).bindProperty(
            "title",
            page.as(gobject.Object),
            "title",
            .{ .sync_create = true },
        );
        _ = tab.as(gobject.Object).bindProperty(
            "tooltip",
            page.as(gobject.Object),
            "tooltip",
            .{ .sync_create = true },
        );

        return page;
    }

    pub const SelectTab = union(enum) {
        previous,
        next,
        last,
        n: usize,
    };

    /// Select the tab as requested. Returns true if the tab selection
    /// changed.
    pub fn selectTab(self: *Self, n: SelectTab) bool {
        const priv = self.private();
        const tab_view = priv.tab_view;

        // Get our current tab numeric position
        const selected = tab_view.getSelectedPage() orelse return false;
        const current = tab_view.getPagePosition(selected);

        // Get our total
        const total = tab_view.getNPages();

        const goto: c_int = switch (n) {
            .previous => if (current > 0)
                current - 1
            else
                total - 1,

            .next => if (current < total - 1)
                current + 1
            else
                0,

            .last => total - 1,

            .n => |v| n: {
                // 1-indexed
                if (v == 0) return false;

                const n_int = std.math.cast(
                    c_int,
                    v,
                ) orelse return false;
                break :n @min(n_int - 1, total - 1);
            },
        };
        assert(goto >= 0);
        assert(goto < total);

        // If our target is the same as our current then we do nothing.
        if (goto == current) return false;

        // Add the page and select it
        const page = tab_view.getNthPage(goto);
        tab_view.setSelectedPage(page);

        return true;
    }

    /// Move the tab containing the given surface by the given amount.
    /// Returns if this affected any tab positioning.
    pub fn moveTab(
        self: *Self,
        surface: *Surface,
        amount: isize,
    ) bool {
        const priv = self.private();
        const tab_view = priv.tab_view;

        // If we have one tab we never move.
        const total = tab_view.getNPages();
        if (total == 1) return false;

        // Get the tab that contains the given surface.
        const tab = ext.getAncestor(
            Tab,
            surface.as(gtk.Widget),
        ) orelse return false;

        // Get the page position that contains the tab.
        const page = tab_view.getPage(tab.as(gtk.Widget));
        const pos = tab_view.getPagePosition(page);

        // Move it
        const desired_pos: c_int = desired: {
            const initial: c_int = @intCast(pos + amount);
            const max = total - 1;
            break :desired if (initial < 0)
                max + initial + 1
            else if (initial > max)
                initial - max - 1
            else
                initial;
        };
        assert(desired_pos >= 0);
        assert(desired_pos < total);

        return tab_view.reorderPage(page, desired_pos) != 0;
    }

    pub fn moveTabToNewWindow(self: *Self, surface: *Surface) bool {
        const tab_view = self.private().tab_view;
        const tab = ext.getAncestor(
            Tab,
            surface.as(gtk.Widget),
        ) orelse return false;
        const page = tab_view.getPage(tab.as(gtk.Widget));

        // Skip if this is the only tab in the existing window
        if (tab_view.getNPages() <= 1) return false;

        const app = Application.default();
        const window = Window.new(app, .none);

        tab_view.transferPage(
            page,
            window.private().tab_view,
            0,
        );
        window.as(gtk.Window).present();
        return true;
    }

    pub fn toggleTabOverview(self: *Self) void {
        const priv = self.private();
        const tab_overview = priv.tab_overview;
        const is_open = tab_overview.getOpen() != 0;
        tab_overview.setOpen(@intFromBool(!is_open));
    }

    /// Toggle the visible property.
    pub fn toggleVisibility(self: *Self) void {
        const widget = self.as(gtk.Widget);
        widget.setVisible(@intFromBool(widget.isVisible() == 0));
    }

    /// Updates various appearance properties. This should always be safe
    /// to call multiple times. This should be called whenever a change
    /// happens that might affect how the window appears (config change,
    /// fullscreen, etc.).
    fn syncAppearance(self: *Self) void {
        const priv = self.private();
        const widget = self.as(gtk.Widget);

        // Toggle style classes based on whether we're using CSDs or SSDs.
        //
        // These classes are defined in the gtk.Window documentation:
        // https://docs.gtk.org/gtk4/class.Window.html#css-nodes.
        {
            // Reset all style classes first
            inline for (&.{
                "ssd",
                "csd",
                "solid-csd",
                "no-border-radius",
            }) |class|
                widget.removeCssClass(class);

            const csd_enabled = priv.winproto.clientSideDecorationEnabled();
            self.as(gtk.Window).setDecorated(@intFromBool(csd_enabled));

            if (csd_enabled) {
                const display = widget.getDisplay();

                // We do the exact same check GTK is doing internally and toggle
                // either the `csd` or `solid-csd` style, based on whether the user's
                // window manager is deemed _non-compositing_.
                //
                // In practice this only impacts users of traditional X11 window
                // managers (e.g. i3, dwm, awesomewm, etc.) and not X11 desktop
                // environments or Wayland compositors/DEs.
                if (display.isRgba() != 0 and display.isComposited() != 0) {
                    widget.addCssClass("csd");
                } else {
                    widget.addCssClass("solid-csd");
                }
            } else {
                widget.addCssClass("ssd");
                // Fix any artifacting that may occur in window corners.
                widget.addCssClass("no-border-radius");
            }
        }

        // Trigger all our dynamic properties that depend on the config.
        inline for (&.{
            "headerbar-visible",
            "tabs-autohide",
            "tabs-inverted",
            "tabs-visible",
            "tabs-wide",
            "toolbar-style",
            "titlebar-style",
        }) |key| {
            self.as(gobject.Object).notifyByPspec(
                @field(properties, key).impl.param_spec,
            );
        }

        // Remainder uses the config
        const config = if (priv.config) |v| v.get() else return;

        // Only add a solid background if we're opaque, either through the
        // window override action, or by the configured background opacity.
        self.toggleCssClass(
            "background",
            priv.background_opaque or config.@"background-opacity" >= 1,
        );

        // Move the tab bar to the proper location.
        priv.toolbar.remove(priv.tab_bar.as(gtk.Widget));
        switch (config.@"gtk-tabs-location") {
            .top => priv.toolbar.addTopBar(priv.tab_bar.as(gtk.Widget)),
            .bottom => priv.toolbar.addBottomBar(priv.tab_bar.as(gtk.Widget)),
        }

        // Do our window-protocol specific appearance sync.
        priv.winproto.syncAppearance() catch |err| {
            log.warn("failed to sync winproto appearance error={}", .{err});
        };
    }

    /// Sync the state of any actions on this window.
    fn syncActions(self: *Self) void {
        const has_selection = selection: {
            const surface = self.getActiveSurface() orelse
                break :selection false;
            const core_surface = surface.core() orelse
                break :selection false;
            break :selection core_surface.hasSelection();
        };

        const action_map: *gio.ActionMap = gobject.ext.cast(
            gio.ActionMap,
            self,
        ) orelse return;
        const action: *gio.SimpleAction = gobject.ext.cast(
            gio.SimpleAction,
            action_map.lookupAction("copy") orelse return,
        ) orelse return;
        action.setEnabled(@intFromBool(has_selection));
    }

    fn toggleCssClass(self: *Self, class: [:0]const u8, value: bool) void {
        const widget = self.as(gtk.Widget);
        if (value)
            widget.addCssClass(class.ptr)
        else
            widget.removeCssClass(class.ptr);
    }

    /// Perform a binding action on the window's active surface.
    fn performBindingAction(
        self: *Self,
        action: input.Binding.Action,
    ) void {
        const surface = self.getActiveSurface() orelse return;
        const core_surface = surface.core() orelse return;
        _ = core_surface.performBindingAction(action) catch |err| {
            log.warn("error performing binding action error={}", .{err});
            return;
        };
    }

    /// Queue a simple text-based toast. All text-based toasts share the
    /// same timeout for consistency.
    ///
    // This is not `pub` because we should be using signals emitted by
    // other widgets to trigger our toasts. Other objects should not
    // trigger toasts directly.
    fn addToast(self: *Self, title: [*:0]const u8) void {
        const toast = adw.Toast.new(title);
        toast.setTimeout(3);
        self.private().toast_overlay.addToast(toast);
    }

    fn connectSurfaceHandlers(
        self: *Self,
        tree: *const Surface.Tree,
    ) void {
        const priv = self.private();
        var it = tree.iterator();
        while (it.next()) |entry| {
            const surface = entry.view;
            // Before adding any new signal handlers, disconnect any that we may
            // have added before. Otherwise we may get multiple handlers for the
            // same signal.
            _ = gobject.signalHandlersDisconnectMatched(
                surface.as(gobject.Object),
                .{ .data = true },
                0,
                0,
                null,
                null,
                self,
            );

            _ = Surface.signals.@"present-request".connect(
                surface,
                *Self,
                surfacePresentRequest,
                self,
                .{},
            );
            _ = Surface.signals.@"clipboard-write".connect(
                surface,
                *Self,
                surfaceClipboardWrite,
                self,
                .{},
            );
            _ = Surface.signals.menu.connect(
                surface,
                *Self,
                surfaceMenu,
                self,
                .{},
            );
            _ = Surface.signals.@"toggle-fullscreen".connect(
                surface,
                *Self,
                surfaceToggleFullscreen,
                self,
                .{},
            );
            _ = Surface.signals.@"toggle-maximize".connect(
                surface,
                *Self,
                surfaceToggleMaximize,
                self,
                .{},
            );

            // If we've never had a surface initialize yet, then we register
            // this signal. Its theoretically possible to launch multiple surfaces
            // before init so we could register this on multiple and that is not
            // a problem because we'll check the flag again in each handler.
            if (!priv.surface_init) {
                _ = Surface.signals.init.connect(
                    surface,
                    *Self,
                    surfaceInit,
                    self,
                    .{},
                );
            }
        }
    }

    /// Disconnect all the surface handlers for the given tree. This should
    /// be called whenever a tree is no longer present in the window, e.g.
    /// when a tab is detached or the tree changes.
    fn disconnectSurfaceHandlers(
        self: *Self,
        tree: *const Surface.Tree,
    ) void {
        var it = tree.iterator();
        while (it.next()) |entry| {
            const surface = entry.view;
            _ = gobject.signalHandlersDisconnectMatched(
                surface.as(gobject.Object),
                .{ .data = true },
                0,
                0,
                null,
                null,
                self,
            );
        }
    }

    /// Callback to handle this window becoming active or inactive.
    /// Triggered by propIsActive with a timeout to debounce temporary
    /// changes in active state.
    fn handleActiveState(ud: ?*anyopaque) callconv(.c) c_int {
        const self: *Self = @ptrCast(@alignCast(ud orelse return 0));
        const priv = self.private();
        priv.handle_active_state_source = null;

        // Hide quick-terminal if set to autohide
        if (self.isQuickTerminal()) {
            if (self.getConfig()) |cfg| {
                if (cfg.get().@"quick-terminal-autohide" and
                    self.as(gtk.Window).isActive() == 0 and
                    self.as(gtk.Widget).isVisible() == 1)
                {
                    self.toggleVisibility();
                }
            }
        }

        // Don't change urgency if we're not the active window.
        if (self.as(gtk.Window).isActive() == 0) return 0;

        self.winproto().setUrgent(false) catch |err| {
            log.warn(
                "winproto failed to reset urgency={}",
                .{err},
            );
        };
        return 0;
    }

    //---------------------------------------------------------------
    // Properties

    /// Whether this terminal is a quick terminal or not.
    pub fn isQuickTerminal(self: *Self) bool {
        return self.private().quick_terminal;
    }

    /// Get the currently active surface. See the "active-surface" property.
    /// This does not ref the value.
    pub fn getActiveSurface(self: *Self) ?*Surface {
        const tab = self.getSelectedTab() orelse return null;
        return tab.getActiveSurface();
    }

    /// Returns the configuration for this window. The reference count
    /// is not increased.
    pub fn getConfig(self: *Self) ?*Config {
        return self.private().config;
    }

    /// Get the tab view for this window.
    pub fn getTabView(self: *Self) *adw.TabView {
        return self.private().tab_view;
    }

    /// Get the current window decoration value for this window.
    pub fn getWindowDecoration(self: *Self) configpkg.WindowDecoration {
        const priv = self.private();
        if (priv.window_decoration) |v| return v;
        if (priv.config) |v| return v.get().@"window-decoration";
        return .auto;
    }

    /// Resize the window so that the given surface is the given size, as
    /// requested by the running program. See `apprt.action.ResizeWindow`.
    /// This is only done if the surface is the only terminal in the window
    /// and the compositor doesn't own the window size.
    pub fn resizeSurface(
        self: *Self,
        surface: *Surface,
        size: apprt.action.ResizeWindow,
    ) bool {
        if (self.isQuickTerminal() or
            self.isMaximized() or
            self.isFullscreen() or
            self.isTiled()) return false;
        if (self.getTabView().getNPages() != 1) return false;
        const tree = ext.getAncestor(
            SplitTree,
            surface.as(gtk.Widget),
        ) orelse return false;
        if (tree.getIsSplit()) return false;

        // The requested size is in the surface's content scale, which also
        // includes the font DPI, so we compute the change in device pixels
        // and then convert it to the window's logical pixels. Resizing the
        // window by the change accounts for the headerbar and tab bar.
        const scale = surface.getContentScale();
        const current = surface.getSize();
        const factor: f32 = @floatFromInt(self.as(gtk.Widget).getScaleFactor());
        const dw = resizeDelta(size.width, scale.x, current.width, factor);
        const dh = resizeDelta(size.height, scale.y, current.height, factor);

        const widget = self.as(gtk.Widget);
        self.private().resize_requested = true;
        self.as(gtk.Window).setDefaultSize(
            widget.getWidth() + dw,
            widget.getHeight() + dh,
        );
        return true;
    }

    /// Returns the change in logical pixels from the current device pixel
    /// size to the requested size, or zero if the requested size is zero.
    fn resizeDelta(requested: u32, scale: f32, current: u32, factor: f32) c_int {
        if (requested == 0) return 0;
        const px = @as(f32, @floatFromInt(requested)) * scale;
        return @intFromFloat(@round((px - @as(f32, @floatFromInt(current))) / factor));
    }

    /// Window-level handler for the `toggle_background_opacity` action;
    /// toggles the window background opacity between transparent and opaque.
    pub fn toggleBackgroundOpacity(self: *Self) void {
        const priv = self.private();
        priv.background_opaque = !priv.background_opaque;
        self.syncAppearance();
    }

    /// Toggle the window decorations for this window.
    pub fn toggleWindowDecorations(self: *Self) void {
        const priv = self.private();

        if (priv.window_decoration) |_| {
            // Unset any previously set window decoration settings
            self.setWindowDecoration(null);
            return;
        }

        const config = if (priv.config) |v| v.get() else return;
        self.setWindowDecoration(switch (config.@"window-decoration") {
            // Use auto when the decoration is initially none
            .none => .auto,

            // Anything non-none to none
            .auto, .client, .server => .none,
        });
    }

    /// Set the window decoration override for this window. If this is null,
    /// then we'll revert back to the configuration's default.
    fn setWindowDecoration(
        self: *Self,
        new_: ?configpkg.WindowDecoration,
    ) void {
        const priv = self.private();
        priv.window_decoration = new_;
        self.syncAppearance();
    }

    /// Get the currently selected tab as a Tab object.
    fn getSelectedTab(self: *Self) ?*Tab {
        const priv = self.private();
        const page = priv.tab_view.getSelectedPage() orelse return null;
        const child = page.getChild();
        assert(gobject.ext.isA(child, Tab));
        return gobject.ext.cast(Tab, child);
    }

    /// Returns true if this window needs confirmation before quitting.
    fn getNeedsConfirmQuit(self: *Self) bool {
        const priv = self.private();
        const n = priv.tab_view.getNPages();
        assert(n >= 0);

        for (0..@intCast(n)) |i| {
            const page = priv.tab_view.getNthPage(@intCast(i));
            const child = page.getChild();
            const tab = gobject.ext.cast(Tab, child) orelse {
                log.warn("unexpected non-Tab child in tab view", .{});
                continue;
            };
            if (tab.getNeedsConfirmQuit()) return true;
        }

        return false;
    }

    fn isFullscreen(self: *Window) bool {
        return self.as(gtk.Window).isFullscreen() != 0;
    }

    fn isMaximized(self: *Window) bool {
        return self.as(gtk.Window).isMaximized() != 0;
    }

    fn isTiled(self: *Window) bool {
        const surface = self.as(gtk.Native).getSurface() orelse return false;
        const toplevel = gobject.ext.cast(gdk.Toplevel, surface) orelse return false;
        return toplevel.getState().tiled;
    }

    fn getHeaderbarVisible(self: *Self) bool {
        const priv = self.private();

        // Never display the header bar when CSDs are disabled.
        const csd_enabled = priv.winproto.clientSideDecorationEnabled();
        if (!csd_enabled) return false;

        // Never display the header bar as a quick terminal.
        if (priv.quick_terminal) return false;

        // If we're fullscreen we never show the header bar.
        if (self.isFullscreen()) return false;

        // The remainder needs a config
        const config_obj = self.private().config orelse return true;
        const config = config_obj.get();

        // *Conditionally* disable the header bar when maximized, and
        // gtk-titlebar-hide-when-maximized is set
        if (self.isMaximized() and config.@"gtk-titlebar-hide-when-maximized") {
            return false;
        }

        return switch (config.@"gtk-titlebar-style") {
            // If the titlebar style is tabs never show the titlebar.
            .tabs => false,

            // If the titlebar style is native show the titlebar if configured
            // to do so.
            .native => config.@"gtk-titlebar",
        };
    }

    fn getTabsAutohide(self: *Self) bool {
        const priv = self.private();
        const config = if (priv.config) |v| v.get() else return true;

        return switch (config.@"gtk-titlebar-style") {
            // If the titlebar style is tabs we cannot autohide.
            .tabs => false,

            .native => switch (config.@"window-show-tab-bar") {
                // Auto we always autohide... obviously.
                .auto => true,

                // Always we never autohide because we always show the tab bar.
                .always => false,

                // Never we autohide because it doesn't actually matter,
                // since getTabsVisible will return false.
                .never => true,
            },
        };
    }

    fn getTabsVisible(self: *Self) bool {
        const priv = self.private();
        const config = if (priv.config) |v| v.get() else return true;

        switch (config.@"gtk-titlebar-style") {
            .tabs => {
                // *Conditionally* disable the tab bar when maximized, the titlebar
                // style is tabs, and gtk-titlebar-hide-when-maximized is set.
                if (self.isMaximized() and config.@"gtk-titlebar-hide-when-maximized") return false;

                // If the titlebar style is tabs the tab bar must always be visible.
                return true;
            },
            .native => {
                return switch (config.@"window-show-tab-bar") {
                    .always, .auto => true,
                    .never => false,
                };
            },
        }
    }

    fn getTabsInverted(self: *Self) bool {
        const priv = self.private();
        const config = if (priv.config) |v| v.get() else return false;
        return config.@"gtk-tabs-inverted";
    }

    fn getTabsWide(self: *Self) bool {
        const priv = self.private();
        const config = if (priv.config) |v| v.get() else return true;
        return config.@"gtk-wide-tabs";
    }

    fn getToolbarStyle(self: *Self) adw.ToolbarStyle {
        const priv = self.private();
        const config = if (priv.config) |v| v.get() else return .raised;
        return switch (config.@"gtk-toolbar-style") {
            .flat => .flat,
            .raised => .raised,
            .@"raised-border" => .raised_border,
        };
    }

    fn getTitlebarStyle(self: *Self) TitlebarStyle {
        const priv = self.private();
        const config = if (priv.config) |v| v.get() else return .native;
        return config.@"gtk-titlebar-style";
    }

    fn propConfig(
        _: *adw.ApplicationWindow,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        const priv = self.private();
        if (priv.config) |config_obj| {
            const config = config_obj.get();
            if (config.@"app-notifications".@"config-reload") {
                self.addToast(i18n._("Reloaded the configuration"));
            }
        }

        self.syncAppearance();
    }

    fn propIsActive(
        _: *gtk.Window,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        const priv = self.private();

        // Use a timeout callback to wait for focus state to settle,
        // because depending on the windowing backend the window might
        // become inactive and immediately active again. This happens
        // e.g. on Wayland when opening a context menu or a submenu
        // inside a context menu.
        if (priv.handle_active_state_source == null) {
            priv.handle_active_state_source = glib.timeoutAddFull(
                // Use priority of an idle callback instead of the higher
                // default timeout priority. This allows us to use a shorter
                // timeout duration.
                glib.PRIORITY_DEFAULT_IDLE,
                // 50ms was chosen to be conservative. From testing we know
                // that, depending on the backend and system performance, a
                // shorter timeout or just an idle callback can be enough for
                // the focus to settle. On the other hand a delay of e.g. 10ms
                // does not work reliably on some slow systems. The downside
                // of a high value is that some operations in handleActiveState,
                // e.g. hiding the quick-terminal, will be visibly delayed.
                // However, 50ms should barely be noticeable. We can change
                // this in the future if necessary.
                50,
                handleActiveState,
                self,
                null,
            );
        }
    }

    fn propGdkSurfaceDims(
        _: *gdk.Surface,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        // A narrower window gives each tab less room, so the titles have to be
        // recut. setTitleBudget is a no-op when the budget is unchanged, which
        // is most of the pixels of a drag.
        self.updateTabTitleBudget();

        // X11 needs to fix blurring on resize, but winproto implementations
        // could do anything.
        self.private().winproto.resizeEvent() catch |err| {
            log.warn(
                "winproto resize event failed error={}",
                .{err},
            );
        };
    }

    fn toplevelComputeSize(
        _: *gdk.Toplevel,
        size: *gdk.ToplevelSize,
        self: *Self,
    ) callconv(.c) void {
        // The compositor/quick terminal own the size in these states.
        if (self.isMaximized() or
            self.isFullscreen() or
            self.isQuickTerminal()) return;

        // Let GTK apply the default size set by a requested resize.
        const priv = self.private();
        if (priv.resize_requested) {
            priv.resize_requested = false;
            return;
        }

        // If there's no GdkSurface yet these dimensions will be zero size which
        // will make the window start out as small as possible. These checks ensure
        // we don't start with a 0, 0 window size.
        const gdk_surface = self.as(gtk.Native).getSurface() orelse return;
        const w = gdk_surface.getWidth();
        const h = gdk_surface.getHeight();
        if (w <= 0 or h <= 0) return;

        // GTK clamps the requested size to the compositor-reported bounds, which
        // go stale when the window moves to a larger monitor. Only re-assert the
        // current size when it exceeds those bounds; otherwise let GTK's default
        // sizing win so a freshly-mapped window isn't forced to a tiny size.
        var bounds_w: c_int = undefined;
        var bounds_h: c_int = undefined;
        size.getBounds(&bounds_w, &bounds_h);

        if (bounds_w <= 0 or bounds_h <= 0) return;
        if (w <= bounds_w and h <= bounds_h) return;

        size.setSize(w, h);
    }

    fn propFullscreened(
        _: *adw.ApplicationWindow,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        self.syncAppearance();
    }

    fn propMaximized(
        _: *adw.ApplicationWindow,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        self.syncAppearance();
    }

    fn propMenuActive(
        button: *gtk.MenuButton,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        // We only care if we're activating. If we're activating then
        // we need to check the validity of our menu items.
        const active = button.getActive() != 0;
        if (!active) return;

        self.syncActions();
    }

    fn propQuickTerminal(
        _: *adw.ApplicationWindow,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        const priv = self.private();
        if (priv.surface_init) {
            log.warn("quick terminal property can't be changed after surfaces have been initialized", .{});
            return;
        }

        if (priv.quick_terminal) {
            // Initialize the quick terminal at the app-layer
            Application.default().winproto().initQuickTerminal(self) catch |err| {
                log.warn("failed to initialize quick terminal error={}", .{err});
                return;
            };
        }
    }

    fn propScaleFactor(
        _: *adw.ApplicationWindow,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        // On some platforms (namely X11) we need to refresh our appearance when
        // the scale factor changes. In theory this could be more fine-grained as
        // a full refresh could be expensive, but a) this *should* be rare, and
        // b) quite noticeable visual bugs would occur if this is not present.
        self.private().winproto.syncAppearance() catch |err| {
            log.warn(
                "failed to sync appearance after scale factor has been updated={}",
                .{err},
            );
            return;
        };
    }

    fn closureTitlebarStyleIsTab(
        _: *Self,
        value: TitlebarStyle,
    ) callconv(.c) c_int {
        return @intFromBool(switch (value) {
            .native => false,
            .tabs => true,
        });
    }

    pub fn setTitleOverride(self: *Self, title: ?[]const u8) void {
        const priv: *Private = self.private();

        if (priv.title_override) |v| glib.free(@ptrCast(@constCast(v)));
        priv.title_override = null;

        if (title) |v| priv.title_override = glib.ext.dupeZ(u8, v);

        self.as(gobject.Object).notifyByPspec(properties.@"title-override".impl.param_spec);
    }

    fn titleDialogSet(_: *TitleDialog, title_: [*:0]const u8, self: *Self) callconv(.c) void {
        const title = std.mem.span(title_);
        self.setTitleOverride(if (title.len == 0) null else title);
    }

    pub fn promptWindowTitle(self: *Self) void {
        const priv: *Private = self.private();

        var value = std.mem.zeroes(gobject.Value);
        _ = value.init(gobject.ext.types.string);
        defer value.unset();

        self.as(gobject.Object).getProperty("title", &value);

        const title_: ?[*:0]const u8 = value.getString();
        const title: ?[:0]const u8 = if (title_) |v| std.mem.span(v) else null;

        const dialog = TitleDialog.new(.window, priv.title_override orelse title);
        _ = TitleDialog.signals.set.connect(
            dialog,
            *Self,
            titleDialogSet,
            self,
            .{},
        );

        dialog.present(self.as(gtk.Widget));
    }

    fn closureTitle(
        _: *Self,
        _: ?*Config,
        title_: ?[*:0]const u8,
        title_override_: ?[*:0]const u8,
    ) callconv(.c) ?[*:0]const u8 {
        if (title_override_) |v| return glib.ext.dupeZ(u8, std.mem.span(v));
        if (title_) |v| return glib.ext.dupeZ(u8, std.mem.span(v));
        return glib.ext.dupeZ(u8, "Ghostty");
    }

    fn closureSubtitle(
        _: *Self,
        config_: ?*Config,
        pwd_: ?[*:0]const u8,
    ) callconv(.c) ?[*:0]const u8 {
        const config = if (config_) |v| v.get() else return null;
        return switch (config.@"window-subtitle") {
            .false => null,
            .@"working-directory" => pwd: {
                const pwd = pwd_ orelse return null;
                break :pwd glib.ext.dupeZ(u8, std.mem.span(pwd));
            },
        };
    }

    //---------------------------------------------------------------
    // Virtual methods

    fn dispose(self: *Self) callconv(.c) void {
        const priv = self.private();

        if (priv.handle_active_state_source) |v| {
            if (glib.Source.remove(v) == 0) {
                log.warn("unable to remove handle active state source", .{});
            }
            priv.handle_active_state_source = null;
        }

        priv.command_palette.deinit();

        if (priv.style_dark_handler != 0) {
            gobject.signalHandlerDisconnect(
                adw.StyleManager.getDefault().as(gobject.Object),
                priv.style_dark_handler,
            );
            priv.style_dark_handler = 0;
        }

        if (priv.config) |v| {
            v.unref();
            priv.config = null;
        }

        priv.tab_bindings.setSource(null);

        gtk.Widget.disposeTemplate(
            self.as(gtk.Widget),
            getGObjectType(),
        );

        gobject.Object.virtual_methods.dispose.call(
            Class.parent,
            self.as(Parent),
        );
    }

    fn finalize(self: *Self) callconv(.c) void {
        const priv = self.private();
        priv.tab_bindings.unref();
        priv.winproto.deinit();
        if (priv.title_override) |v| glib.free(@ptrCast(@constCast(v)));

        gobject.Object.virtual_methods.finalize.call(
            Class.parent,
            self.as(Parent),
        );
    }

    //---------------------------------------------------------------
    // Signal handlers

    fn windowRealize(_: *gtk.Widget, self: *Window) callconv(.c) void {
        const app = Application.default();

        // Initialize our window protocol logic
        if (winprotopkg.Window.init(
            app.allocator(),
            app.winproto(),
            self,
        )) |wp| {
            self.private().winproto = wp;
        } else |err| {
            log.warn("failed to initialize window protocol error={}", .{err});
            return;
        }

        // We need to setup resize notifications on our surface,
        // which is only available after the window had been realized.
        if (self.as(gtk.Native).getSurface()) |gdk_surface| {
            _ = gobject.Object.signals.notify.connect(
                gdk_surface,
                *Self,
                propGdkSurfaceDims,
                self,
                .{ .detail = "width" },
            );
            _ = gobject.Object.signals.notify.connect(
                gdk_surface,
                *Self,
                propGdkSurfaceDims,
                self,
                .{ .detail = "height" },
            );
            // Connect after GTK's compute-size handler so our size wins.
            if (gobject.ext.cast(gdk.Toplevel, gdk_surface)) |toplevel| {
                _ = gdk.Toplevel.signals.compute_size.connect(
                    toplevel,
                    *Self,
                    toplevelComputeSize,
                    self,
                    .{ .after = true },
                );
            }
        }

        // Project swatches carry their colour inside an SVG, so they have to be
        // rebuilt when the theme changes rather than following the stylesheet.
        //
        // The style manager is a process-wide singleton and outlives every
        // window, so this handler MUST be disconnected in dispose. Leaving it
        // connected would leave the singleton holding a pointer to a freed
        // window and calling into it on the next theme change.
        self.private().style_dark_handler = gobject.Object.signals.notify.connect(
            adw.StyleManager.getDefault(),
            *Self,
            styleManagerDark,
            self,
            .{ .detail = "dark" },
        );

        // Notify every displayed surface when the compositor changes the
        // Wayland xdg_toplevel suspended state.
        _ = gobject.Object.signals.notify.connect(
            self.as(gtk.Window),
            *Self,
            propSuspended,
            self,
            .{ .detail = "suspended" },
        );

        // When we are realized we always setup our appearance since this
        // calls some winproto functions.
        self.syncAppearance();
    }

    fn propSuspended(
        _: *gtk.Window,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        const tab = self.getSelectedTab() orelse return;
        const tree = tab.getSurfaceTree() orelse return;

        var it = tree.iterator();
        while (it.next()) |entry| entry.view.updateOcclusion();
    }

    fn btnNewTab(_: *adw.SplitButton, self: *Self) callconv(.c) void {
        self.performBindingAction(.new_tab);
    }

    fn tabOverviewCreateTab(
        _: *adw.TabOverview,
        self: *Self,
    ) callconv(.c) *adw.TabPage {
        return self.newTabPage(if (self.getActiveSurface()) |v| v.core() else null, .tab, .none);
    }

    fn tabOverviewOpen(
        tab_overview: *adw.TabOverview,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        // We only care about when the tab overview is closed.
        if (tab_overview.getOpen() != 0) return;

        // On tab overview close, focus is sometimes lost. This is an
        // upstream issue in libadwaita[1]. When this is resolved we
        // can put a runtime version check here to avoid this workaround.
        //
        // Our workaround is to start a timer after 500ms to refocus
        // the currently selected tab. We choose 500ms because the adw
        // animation is 400ms.
        //
        // [1]: https://gitlab.gnome.org/GNOME/libadwaita/-/issues/670

        // If we have an old timer remove it
        const priv = self.private();
        if (priv.tab_overview_focus_timer) |timer| {
            _ = glib.Source.remove(timer);
        }

        // Restart our timer
        priv.tab_overview_focus_timer = glib.timeoutAdd(
            500,
            tabOverviewFocusTimer,
            self,
        );
    }

    fn tabOverviewFocusTimer(
        ud: ?*anyopaque,
    ) callconv(.c) c_int {
        const self: *Self = @ptrCast(@alignCast(ud orelse return 0));

        // Always note our timer is removed
        self.private().tab_overview_focus_timer = null;

        // Get our currently active surface which should respect the newly
        // selected tab. Grab focus.
        const surface = self.getActiveSurface() orelse return 0;
        surface.grabFocus();

        // Remove the timer
        return 0;
    }

    fn windowCloseRequest(
        _: *gtk.Window,
        self: *Self,
    ) callconv(.c) c_int {
        if (self.getNeedsConfirmQuit()) {
            // Show a confirmation dialog
            const dialog: *CloseConfirmationDialog = .new(.window);
            _ = CloseConfirmationDialog.signals.@"close-request".connect(
                dialog,
                *Self,
                closeConfirmationClose,
                self,
                .{},
            );

            // Show it
            dialog.present(self.as(gtk.Widget));
            return @intFromBool(true);
        }

        self.as(gtk.Window).destroy();
        return @intFromBool(false);
    }

    fn closeConfirmationClose(
        _: *CloseConfirmationDialog,
        self: *Self,
    ) callconv(.c) void {
        self.as(gtk.Window).destroy();
    }

    fn closeConfirmationCloseTab(
        _: *CloseConfirmationDialog,
        page: *adw.TabPage,
    ) callconv(.c) void {
        const tab_view = ext.getAncestor(
            adw.TabView,
            page.getChild().as(gtk.Widget),
        ) orelse {
            log.warn("close confirmation called for non-existent page", .{});
            return;
        };
        tab_view.closePageFinish(page, @intFromBool(true));
    }

    fn closeConfirmationCancelTab(
        _: *CloseConfirmationDialog,
        page: *adw.TabPage,
    ) callconv(.c) void {
        const tab_view = ext.getAncestor(
            adw.TabView,
            page.getChild().as(gtk.Widget),
        ) orelse {
            log.warn("close confirmation called for non-existent page", .{});
            return;
        };
        tab_view.closePageFinish(page, @intFromBool(false));
    }

    fn tabViewClosePage(
        _: *adw.TabView,
        page: *adw.TabPage,
        self: *Self,
    ) callconv(.c) c_int {
        const priv = self.private();
        const child = page.getChild();
        const tab = gobject.ext.cast(Tab, child) orelse
            return @intFromBool(false);

        // If the tab says it doesn't need confirmation then we go ahead
        // and close immediately.
        if (!tab.getNeedsConfirmQuit()) {
            priv.tab_view.closePageFinish(page, @intFromBool(true));
            return @intFromBool(true);
        }

        // Show a confirmation dialog
        const dialog: *CloseConfirmationDialog = .new(.tab);
        _ = CloseConfirmationDialog.signals.@"close-request".connect(
            dialog,
            *adw.TabPage,
            closeConfirmationCloseTab,
            page,
            .{},
        );
        _ = CloseConfirmationDialog.signals.cancel.connect(
            dialog,
            *adw.TabPage,
            closeConfirmationCancelTab,
            page,
            .{},
        );

        // Show it
        dialog.present(child);
        return @intFromBool(true);
    }

    fn tabViewSelectedPage(
        _: *adw.TabView,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        const priv = self.private();

        // Always reset our binding source in case we have no pages.
        priv.tab_bindings.setSource(null);

        // Get our current page which MUST be a Tab object.
        const page = priv.tab_view.getSelectedPage() orelse return;
        const child = page.getChild();
        assert(gobject.ext.isA(child, Tab));

        // Setup our binding group. This ensures things like the title
        // are synced from the active tab.
        priv.tab_bindings.setSource(child.as(gobject.Object));

        // If the tab was previously marked as needing attention
        // (e.g. due to a bell character), we now unmark that
        page.setNeedsAttention(@intFromBool(false));
    }

    fn tabViewPageAttached(
        _: *adw.TabView,
        page: *adw.TabPage,
        _: c_int,
        self: *Self,
    ) callconv(.c) void {
        // Get the attached page which must be a Tab object.
        const child = page.getChild();
        const tab = gobject.ext.cast(Tab, child) orelse return;

        // Attach listeners for the tab.
        _ = Tab.signals.@"close-request".connect(
            tab,
            *Self,
            tabCloseRequest,
            self,
            .{},
        );

        // The project swatch has to be repainted whenever the project changes,
        // and set once now for a tab that arrived with one already — which is
        // the common case, since a new tab inherits its parent's project.
        _ = gobject.Object.signals.notify.connect(
            tab,
            *Self,
            tabProjectChanged,
            self,
            .{ .detail = "project" },
        );
        setTabProjectIcon(page, tab);

        // Attach listeners for the surface.
        //
        // Interesting behavior here that was previously undocumented but
        // I'm going to make it explicit here: we accept all the signals here
        // (like toggle-fullscreen) regardless of whether the surface or tab
        // is focused. At the time of writing this we have no API that could
        // really trigger these that way but its theoretically possible.
        //
        // What is DEFINITELY possible is something like OSC52 triggering
        // a clipboard-write signal on an unfocused tab/surface. We definitely
        // want to show the user a notification about that but our notification
        // right now is a toast that doesn't make it clear WHO used the
        // clipboard. We probably want to change that in the future.
        //
        // I'm not sure how desirable all the above is, and we probably
        // should be thoughtful about future signals here. But all of this
        // behavior is consistent with macOS and the previous GTK apprt,
        // but that behavior was all implicit and not documented, so here
        // I am.
        if (tab.getSurfaceTree()) |tree| {
            self.connectSurfaceHandlers(tree);
        }

        // Keep our surface handlers in sync as the tree changes. This is
        // connected here rather than when the tab is created so that tabs
        // moved between windows notify the window that they are in.
        _ = SplitTree.signals.changed.connect(
            tab.getSplitTree(),
            *Self,
            tabSplitTreeChanged,
            self,
            .{},
        );

        tab.syncColorIndicator();
    }

    /// Paint (or clear) the coloured dot that marks which project a tab
    /// belongs to.
    ///
    /// The tab bar can only show plain text, so the project name itself cannot
    /// be coloured there the way it is in the switcher. `AdwTabPage:icon`
    /// takes an arbitrary `GIcon`, which is the way round: a swatch costs no
    /// characters, and characters are the scarce resource in a crowded tab bar.
    /// The page cannot be reached with `tab.getParent()`: AdwTabView wraps each
    /// child in its own internal container, so the parent is not the view and
    /// the cast silently fails, leaving every swatch unset. Ask the view.
    fn updateTabProjectIcon(self: *Self, tab: *Tab) void {
        const page = self.private().tab_view.getPage(tab.as(gtk.Widget));
        setTabProjectIcon(page, tab);
    }

    fn setTabProjectIcon(page: *adw.TabPage, tab: *Tab) void {
        if (tab.projectIcon()) |icon| {
            defer icon.unref();
            page.setIcon(icon);
        } else {
            page.setIcon(null);
        }
    }

    fn tabProjectChanged(
        tab: *Tab,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        self.updateTabProjectIcon(tab);
    }

    /// Repaint every swatch when the theme flips.
    ///
    /// The dot is an SVG with the colour baked in, so unlike the switcher's
    /// labels it cannot follow the stylesheet on its own.
    fn styleManagerDark(
        _: *adw.StyleManager,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        const priv = self.private();
        const n = priv.tab_view.getNPages();
        var i: c_int = 0;
        while (i < n) : (i += 1) {
            const page = priv.tab_view.getNthPage(i);
            const tab = gobject.ext.cast(Tab, page.getChild()) orelse continue;
            setTabProjectIcon(page, tab);
        }
    }

    fn tabViewPageDetached(
        _: *adw.TabView,
        page: *adw.TabPage,
        _: c_int,
        self: *Self,
    ) callconv(.c) void {
        // We need to get the tab to disconnect the signals.
        const child = page.getChild();
        const tab = gobject.ext.cast(Tab, child) orelse return;
        _ = gobject.signalHandlersDisconnectMatched(
            tab.as(gobject.Object),
            .{ .data = true },
            0,
            0,
            null,
            null,
            self,
        );

        _ = gobject.signalHandlersDisconnectMatched(
            tab.getSplitTree().as(gobject.Object),
            .{ .data = true },
            0,
            0,
            null,
            null,
            self,
        );

        // Remove the tree handlers
        if (tab.getSurfaceTree()) |tree| {
            self.disconnectSurfaceHandlers(tree);
        }
    }

    fn tabViewCreateWindow(
        _: *adw.TabView,
        _: *Self,
    ) callconv(.c) *adw.TabView {
        // Create a new window without creating a new tab.
        const win = gobject.ext.newInstance(
            Self,
            .{
                .application = Application.default(),
            },
        );

        // We have to show it otherwise it'll just be hidden.
        gtk.Window.present(win.as(gtk.Window));

        // Get our tab view
        return win.private().tab_view;
    }

    fn tabCloseRequest(
        tab: *Tab,
        self: *Self,
    ) callconv(.c) void {
        const priv = self.private();
        const page = priv.tab_view.getPage(tab.as(gtk.Widget));
        // TODO: connect close page handler to tab to check for confirmation
        priv.tab_view.closePage(page);
    }

    /// Rough width of one character of a tab title. The label is proportional,
    /// so this is an average, and it is deliberately on the wide side: a title
    /// trimmed slightly too far still identifies the tab, whereas one left too
    /// long has its end eaten by the fading label, and the end is the part that
    /// says which directory this is.
    const tab_title_char_px: c_int = 7;

    /// Width inside a tab that the title never gets: padding plus the close
    /// button.
    const tab_chrome_px: c_int = 56;

    /// AdwTabBar stops shrinking tabs at roughly this width and scrolls the bar
    /// instead, so past that point dividing by the tab count under-reports the
    /// room a title actually has.
    const tab_min_width_px: c_int = 118;

    /// Tell every tab how much room its title has.
    ///
    /// This replaced a fixed eight-tab threshold, which was wrong in both
    /// directions: on a wide window it shortened titles that fit, and on a
    /// narrow one the fading label was already cutting them well before the
    /// eighth tab. Width divided by tab count is the thing the threshold was
    /// standing in for, and it is right there to measure.
    fn updateTabTitleBudget(self: *Self) void {
        const priv = self.private();
        const n = priv.tab_view.getNPages();
        if (n <= 0) return;

        // Before the bar has been allocated a width there is nothing to
        // measure. Zero means "unknown" and leaves titles untouched, which is
        // better than guessing and then having to redo every one of them.
        const bar_width = priv.tab_bar.as(gtk.Widget).getWidth();
        const budget: c_uint = if (bar_width <= 0) 0 else budget: {
            const per_tab = @max(@divTrunc(bar_width, n), tab_min_width_px);
            const usable = per_tab - tab_chrome_px;
            if (usable <= 0) break :budget 1;
            break :budget @intCast(@max(1, @divTrunc(usable, tab_title_char_px)));
        };

        var i: c_int = 0;
        while (i < n) : (i += 1) {
            const page = priv.tab_view.getNthPage(i);
            const tab = gobject.ext.cast(Tab, page.getChild()) orelse continue;
            tab.setTitleBudget(budget);
        }
    }

    fn tabViewNPages(
        _: *adw.TabView,
        _: *gobject.ParamSpec,
        self: *Self,
    ) callconv(.c) void {
        const priv = self.private();
        self.updateTabTitleBudget();
        if (priv.tab_view.getNPages() == 0) {
            // If we have no pages left then we want to close window.

            // If the tab overview is open, then we don't close the window
            // because its a rather abrupt experience. This also fixes an
            // issue where dragging out the last tab in the tab overview
            // won't cause Ghostty to exit.
            if (priv.tab_overview.getOpen() != 0) return;

            self.as(gtk.Window).close();
        }
    }
    fn setupTabMenu(
        _: *adw.TabView,
        page: ?*adw.TabPage,
        self: *Self,
    ) callconv(.c) void {
        self.private().context_menu_page = page;
    }

    fn surfaceClipboardWrite(
        _: *Surface,
        clipboard_type: apprt.Clipboard,
        _: [*:0]const u8,
        cleared: bool,
        self: *Self,
    ) callconv(.c) void {
        // We only toast for the standard clipboard.
        if (clipboard_type != .standard) return;

        // We only toast if configured to
        const priv = self.private();
        const config_obj = priv.config orelse return;
        const config = config_obj.get();
        if (!config.@"app-notifications".@"clipboard-copy") {
            return;
        }

        if (!cleared)
            self.addToast(i18n._("Copied to clipboard"))
        else
            self.addToast(i18n._("Cleared clipboard"));
    }

    fn surfaceMenu(
        _: *Surface,
        self: *Self,
    ) callconv(.c) void {
        self.syncActions();
    }

    fn surfacePresentRequest(
        surface: *Surface,
        self: *Self,
    ) callconv(.c) void {
        // Verify that this surface is actually in this window.
        {
            const surface_window = ext.getAncestor(
                Self,
                surface.as(gtk.Widget),
            ) orelse {
                log.warn(
                    "present request called for non-existent surface",
                    .{},
                );
                return;
            };
            if (surface_window != self) {
                log.warn(
                    "present request called for surface in different window",
                    .{},
                );
                return;
            }
        }

        // Get the tab for this surface.
        const tab = ext.getAncestor(
            Tab,
            surface.as(gtk.Widget),
        ) orelse {
            log.warn("present request surface not found", .{});
            return;
        };

        // Get the page that contains this tab
        const priv = self.private();
        const tab_view = priv.tab_view;
        const page = tab_view.getPage(tab.as(gtk.Widget));
        tab_view.setSelectedPage(page);

        // Grab focus
        surface.grabFocus();

        // Bring the window to the front.
        self.as(gtk.Window).present();
    }

    fn surfaceToggleFullscreen(
        surface: *Surface,
        self: *Self,
    ) callconv(.c) void {
        _ = surface;
        if (self.as(gtk.Window).isFullscreen() != 0) {
            self.as(gtk.Window).unfullscreen();
        } else {
            self.as(gtk.Window).fullscreen();
        }

        // We react to the changes in the propFullscreen callback
    }

    fn surfaceToggleMaximize(
        surface: *Surface,
        self: *Self,
    ) callconv(.c) void {
        _ = surface;
        if (self.as(gtk.Window).isMaximized() != 0) {
            self.as(gtk.Window).unmaximize();
        } else {
            self.as(gtk.Window).maximize();
        }

        // We react to the changes in the propMaximized callback
    }

    fn surfaceInit(
        surface: *Surface,
        self: *Self,
    ) callconv(.c) void {
        const priv = self.private();

        // Make sure we init only once
        if (priv.surface_init) return;
        priv.surface_init = true;

        // Setup our default and minimum size.
        if (surface.getDefaultSize()) |size| {
            self.as(gtk.Window).setDefaultSize(
                @intCast(size.width),
                @intCast(size.height),
            );
        }
        if (surface.getMinSize()) |size| {
            self.as(gtk.Widget).setSizeRequest(
                @intCast(size.width),
                @intCast(size.height),
            );
        }
    }

    fn tabSplitTreeChanged(
        _: *SplitTree,
        old_tree: ?*const Surface.Tree,
        new_tree: ?*const Surface.Tree,
        self: *Self,
    ) callconv(.c) void {
        if (old_tree) |tree| {
            self.disconnectSurfaceHandlers(tree);
        }

        if (new_tree) |tree| {
            self.connectSurfaceHandlers(tree);
        }
    }

    fn actionAbout(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Self,
    ) callconv(.c) void {
        const name = "Ghostty";
        const icon = "com.mitchellh.ghostty";
        const website = "https://ghostty.org";

        adw.showAboutDialog(
            self.as(gtk.Widget),
            "application-name",
            name,
            "developer-name",
            i18n._("Ghostty Developers"),
            "application-icon",
            icon,
            "version",
            build_config.version_string.ptr,
            "issue-url",
            "https://github.com/ghostty-org/ghostty/issues",
            "website",
            website,
            @as(?*anyopaque, null),
        );
    }

    fn actionClose(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Self,
    ) callconv(.c) void {
        self.as(gtk.Window).close();
    }

    fn actionCloseTab(
        _: *gio.SimpleAction,
        param_: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        const param = param_ orelse {
            log.warn("win.close-tab called without a parameter", .{});
            return;
        };

        var str: ?[*:0]const u8 = null;
        param.get("&s", &str);

        const mode = std.meta.stringToEnum(
            input.Binding.Action.CloseTabMode,
            std.mem.span(
                str orelse {
                    log.warn("invalid mode provided to win.close-tab", .{});
                    return;
                },
            ),
        ) orelse {
            log.warn("invalid mode provided to win.close-tab: {s}", .{str.?});
            return;
        };

        self.performBindingAction(.{ .close_tab = mode });
    }

    fn actionNewWindow(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.new_window);
    }

    fn actionNewTab(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.new_tab);
    }

    fn actionPromptContextTabTitle(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Self,
    ) callconv(.c) void {
        const tab = self.contextMenuTab() orelse return;
        tab.promptTabTitle();
    }

    /// Both act on the tab that was right-clicked, which is not necessarily
    /// the selected one — that is the whole point of a context menu.
    fn actionPromptContextTabProject(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Self,
    ) callconv(.c) void {
        const tab = self.contextMenuTab() orelse return;
        tab.promptTabProject();
    }

    fn actionCopyContextTabLink(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Self,
    ) callconv(.c) void {
        const tab = self.contextMenuTab() orelse return;
        _ = self.copyTabLink(tab);
    }

    /// The tab the tab-bar context menu was opened on.
    fn contextMenuTab(self: *Self) ?*Tab {
        const page = self.private().context_menu_page orelse return null;
        return gobject.ext.cast(Tab, page.getChild());
    }

    fn actionPromptContextTabColor(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Self,
    ) callconv(.c) void {
        const page = self.private().context_menu_page orelse return;
        const tab = gobject.ext.cast(Tab, page.getChild()) orelse return;
        self.promptTabColor(tab);
    }

    /// Adwaita menus omit GMenu icons; use a dialog of swatch buttons instead.
    fn promptTabColor(_: *Self, tab: *Tab) void {
        const dialog = TabColorDialog.new(tab);
        dialog.present(tab.as(gtk.Widget));
    }

    fn actionPromptSurfaceTitle(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.prompt_surface_title);
    }

    fn actionPromptTabTitle(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.prompt_tab_title);
    }

    fn actionPromptWindowTitle(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.prompt_window_title);
    }

    fn actionPromptWindowName(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.promptWindowName();
    }

    fn actionSplitRight(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.{ .new_split = .right });
    }

    fn actionSplitLeft(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.{ .new_split = .left });
    }

    fn actionSplitUp(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.{ .new_split = .up });
    }

    fn actionSplitDown(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.{ .new_split = .down });
    }

    fn actionCopy(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.{ .copy_to_clipboard = .mixed });
    }

    fn actionPaste(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.paste_from_clipboard);
    }

    fn actionReset(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.reset);
    }

    fn actionClear(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.performBindingAction(.clear_screen);
    }

    fn actionRingBell(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        const priv = self.private();
        const config = if (priv.config) |v| v.get() else return;

        if (config.@"bell-features".system) system: {
            const native = self.as(gtk.Native).getSurface() orelse {
                log.warn("unable to get native surface from window", .{});
                break :system;
            };
            native.beep();
        }

        if (config.@"bell-features".attention) attention: {
            // Dont set urgency if the window is already active.
            if (self.as(gtk.Window).isActive() != 0) break :attention;

            // Request user attention
            self.winproto().setUrgent(true) catch |err| {
                log.warn("winproto failed to set urgency={}", .{err});
            };
        }
    }

    /// Toggle the command palette.
    ///
    /// TODO: accept the surface that toggled the command palette as a parameter
    fn toggleCommandPalette(self: *Window, mode: CommandPalette.Mode) void {
        const priv = self.private();

        // Get a reference to a command palette. First check the weak reference
        // that we save to see if we already have one stored. If we don't then
        // create a new one.
        const command_palette = priv.command_palette.get() orelse command_palette: {
            // Create a fresh command palette. The mode is set before the
            // config is bound so that the initial population below already
            // reflects it.
            const command_palette = CommandPalette.new();
            command_palette.setMode(mode);

            // Synchronize our config to the command palette's config.
            _ = gobject.Object.bindProperty(
                self.as(gobject.Object),
                "config",
                command_palette.as(gobject.Object),
                "config",
                .{ .sync_create = true },
            );

            // Listen to the activate signal to know if the user selected an option in
            // the command palette.
            _ = CommandPalette.signals.trigger.connect(
                command_palette,
                *Window,
                signalCommandPaletteTrigger,
                self,
                .{},
            );

            // Save a weak reference to the command palette. We use a weak reference to avoid
            // reference counting cycles that might cause problems later.
            priv.command_palette.set(command_palette);

            break :command_palette command_palette;
        };
        defer command_palette.unref();

        // Asking for a mode the palette is not currently in means "show me
        // that", not "toggle". Toggling would close a palette that is open in
        // the other mode, which is what made the Browse Keybindings command
        // appear to do nothing.
        if (command_palette.isOpen() and command_palette.getMode() != mode) {
            command_palette.showMode(self, mode);
            return;
        }

        // A palette that survived from a previous invocation may have been
        // opened in the other mode.
        command_palette.setMode(mode);

        // Tell the command palette to toggle itself. If the dialog gets
        // presented (instead of hidden) it will be modal over our window.
        command_palette.toggle(self);
    }

    // React to a signal from a command palette asking an action to be performed.
    fn signalCommandPaletteTrigger(_: *CommandPalette, action: *const input.Binding.Action, self: *Self) callconv(.c) void {
        // If the activation actually has an action, perform it.
        self.performBindingAction(action.*);
    }

    /// React to a GTK action requesting that the command palette be toggled.
    fn actionToggleCommandPalette(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        // TODO: accept the surface that toggled the command palette as a
        // parameter
        self.toggleCommandPalette(.all);
    }

    /// React to a GTK action requesting that the session search be toggled.
    fn actionToggleSessionSearch(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.toggleCommandPalette(.jump);
    }

    fn actionToggleKeybindSearch(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        self.toggleCommandPalette(.keybinds);
    }

    /// Toggle the Ghostty inspector for the active surface.
    fn toggleInspector(self: *Self) void {
        const surface = self.getActiveSurface() orelse return;
        _ = surface.controlInspector(.toggle);
    }

    /// React to a GTK action requesting that the Ghostty inspector be toggled.
    fn actionToggleInspector(
        _: *gio.SimpleAction,
        _: ?*glib.Variant,
        self: *Window,
    ) callconv(.c) void {
        // TODO: accept the surface that toggled the command palette as a
        // parameter
        self.toggleInspector();
    }

    const C = Common(Self, Private);
    pub const as = C.as;
    pub const ref = C.ref;
    pub const unref = C.unref;
    const private = C.private;

    pub const Class = extern struct {
        parent_class: Parent.Class,
        var parent: *Parent.Class = undefined;
        pub const Instance = Self;

        fn init(class: *Class) callconv(.c) void {
            gobject.ext.ensureType(DebugWarning);
            gobject.ext.ensureType(SplitTree);
            gobject.ext.ensureType(Surface);
            gobject.ext.ensureType(Tab);
            gobject.ext.ensureType(TabColorDialog);
            gtk.Widget.Class.setTemplateFromResource(
                class.as(gtk.Widget.Class),
                comptime gresource.blueprint(.{
                    .major = 1,
                    .minor = 4,
                    .name = "window",
                }),
            );

            // Properties
            gobject.ext.registerProperties(class, &.{
                properties.@"active-surface".impl,
                properties.config.impl,
                properties.debug.impl,
                properties.@"headerbar-visible".impl,
                properties.@"quick-terminal".impl,
                properties.@"window-name".impl,
                properties.@"tab-title".impl,
                properties.@"tabs-autohide".impl,
                properties.@"tabs-inverted".impl,
                properties.@"tabs-visible".impl,
                properties.@"tabs-wide".impl,
                properties.@"toolbar-style".impl,
                properties.@"titlebar-style".impl,
                properties.@"title-override".impl,
            });

            // Bindings
            class.bindTemplateChildPrivate("tab_overview", .{});
            class.bindTemplateChildPrivate("tab_bar", .{});
            class.bindTemplateChildPrivate("tab_view", .{});
            class.bindTemplateChildPrivate("toolbar", .{});
            class.bindTemplateChildPrivate("toast_overlay", .{});

            // Template Callbacks
            class.bindTemplateCallback("realize", &windowRealize);
            class.bindTemplateCallback("new_tab", &btnNewTab);
            class.bindTemplateCallback("overview_create_tab", &tabOverviewCreateTab);
            class.bindTemplateCallback("overview_notify_open", &tabOverviewOpen);
            class.bindTemplateCallback("close_request", &windowCloseRequest);
            class.bindTemplateCallback("close_page", &tabViewClosePage);
            class.bindTemplateCallback("page_attached", &tabViewPageAttached);
            class.bindTemplateCallback("page_detached", &tabViewPageDetached);
            class.bindTemplateCallback("setup_tab_menu", &setupTabMenu);
            class.bindTemplateCallback("tab_create_window", &tabViewCreateWindow);
            class.bindTemplateCallback("notify_n_pages", &tabViewNPages);
            class.bindTemplateCallback("notify_selected_page", &tabViewSelectedPage);
            class.bindTemplateCallback("notify_config", &propConfig);
            class.bindTemplateCallback("notify_fullscreened", &propFullscreened);
            class.bindTemplateCallback("notify_is_active", &propIsActive);
            class.bindTemplateCallback("notify_maximized", &propMaximized);
            class.bindTemplateCallback("notify_menu_active", &propMenuActive);
            class.bindTemplateCallback("notify_quick_terminal", &propQuickTerminal);
            class.bindTemplateCallback("notify_scale_factor", &propScaleFactor);
            class.bindTemplateCallback("titlebar_style_is_tabs", &closureTitlebarStyleIsTab);
            class.bindTemplateCallback("computed_title", &closureTitle);
            class.bindTemplateCallback("computed_subtitle", &closureSubtitle);

            // Virtual methods
            gobject.Object.virtual_methods.dispose.implement(class, &dispose);
            gobject.Object.virtual_methods.finalize.implement(class, &finalize);
        }

        pub const as = C.Class.as;
        pub const bindTemplateChildPrivate = C.Class.bindTemplateChildPrivate;
        pub const bindTemplateCallback = C.Class.bindTemplateCallback;
    };
};

test "parseQuery" {
    const testing = std.testing;
    const P = Window.parseQuery;

    // No sigil: everything is "rest", untouched.
    try testing.expectEqual(@as(?Window.Query.Filter, null), P("download").project);
    try testing.expectEqualStrings("download", P("download").rest);

    // A colon is just a character now, which is the point of the change.
    try testing.expectEqual(@as(?Window.Query.Filter, null), P("http://x:8080").project);
    try testing.expectEqualStrings("http://x:8080", P("http://x:8080").rest);

    // Sigil alone, and partial names, so narrowing works while typing.
    try testing.expectEqualStrings("f", P("@f").project.?.named);
    try testing.expectEqualStrings("fo", P("@fo").project.?.named);
    try testing.expectEqualStrings("foo", P("@foo").project.?.named);
    try testing.expectEqualStrings("", P("@foo").rest);

    // Project and rest.
    try testing.expectEqualStrings("foo", P("@foo download").project.?.named);
    try testing.expectEqualStrings("download", P("@foo download").rest);

    // Extra spaces collapse; the rest keeps its own internal spaces.
    try testing.expectEqualStrings("foo", P("  @foo   a b  ").project.?.named);
    try testing.expectEqualStrings("a b", P("  @foo   a b  ").rest);

    // A bare sigil names no project yet, and must behave like an empty query
    // rather than filtering everything away the moment it is typed.
    try testing.expectEqual(@as(?Window.Query.Filter, null), P("@").project);
    try testing.expectEqualStrings("", P("@").rest);
    try testing.expectEqualStrings("", P("").rest);

    // `@ ` — an empty token that was deliberately ended by a space — selects
    // the terminals that have no project. This is the one case a name cannot
    // express, and the only thing separating it from the bare sigil above is
    // that space.
    try testing.expectEqual(Window.Query.Filter.unset, P("@ ").project.?);
    try testing.expectEqualStrings("", P("@ ").rest);
    try testing.expectEqual(Window.Query.Filter.unset, P("  @  ").project.?);
    try testing.expectEqualStrings("", P("  @  ").rest);

    // …and it still leaves room for search text after it.
    try testing.expectEqual(Window.Query.Filter.unset, P("@ log").project.?);
    try testing.expectEqualStrings("log", P("@ log").rest);

    // Typing `@web` passes through `@` but never through `@ `, so narrowing
    // towards a project never flickers through the unprojected list.
    try testing.expectEqualStrings("w", P("@w").project.?.named);

    // A query that starts with something other than a sigil used to keep its
    // leading spaces, because `rest` was seeded from the raw argument and only
    // rewritten inside the sigil loop. `"  log"` then matched nothing.
    try testing.expectEqualStrings("log", P("  log").rest);
    try testing.expectEqualStrings("log", P("  log  ").rest);
    try testing.expectEqual(@as(?Window.Query.Filter, null), P("  log").project);
}

test "parseQuery window sigil" {
    const testing = std.testing;
    const P = Window.parseQuery;

    // `%` names a window, exactly as `@` names a project.
    try testing.expectEqualStrings("left", P("%left").window.?.named);
    try testing.expectEqualStrings("", P("%left").rest);
    try testing.expectEqualStrings("left", P("%left log").window.?.named);
    try testing.expectEqualStrings("log", P("%left log").rest);
    try testing.expectEqual(@as(?Window.Query.Filter, null), P("%left").project);

    // A bare `%` narrows nothing yet, same as a bare `@`.
    try testing.expectEqual(@as(?Window.Query.Filter, null), P("%").window);
    try testing.expectEqualStrings("", P("%").rest);

    // And `% ` selects the terminals in unnamed windows, exactly as `@ `
    // selects the ones with no project. The two sigils answer the same input
    // the same way on purpose.
    try testing.expectEqual(Window.Query.Filter.unset, P("% ").window.?);
    try testing.expectEqual(@as(?Window.Query.Filter, null), P("% ").project);
    try testing.expectEqualStrings("log", P("% log").rest);

    // Both sigils, in either order, mean the same thing.
    for ([_][]const u8{ "%left @web log", "@web %left log" }) |q| {
        try testing.expectEqualStrings("left", P(q).window.?.named);
        try testing.expectEqualStrings("web", P(q).project.?.named);
        try testing.expectEqualStrings("log", P(q).rest);
    }

    // The two kinds mix: no project, in a window called "left".
    try testing.expectEqual(Window.Query.Filter.unset, P("@ %left log").project.?);
    try testing.expectEqualStrings("left", P("@ %left log").window.?.named);
    try testing.expectEqualStrings("log", P("@ %left log").rest);

    // A sigil that is not leading is ordinary text: a stray `%` in a command
    // line or a path must not be read as a filter.
    try testing.expectEqual(@as(?Window.Query.Filter, null), P("make %.o").window);
    try testing.expectEqualStrings("make %.o", P("make %.o").rest);

    // The window is not remembered from a previous parse, and an unnamed
    // window query leaves the project alone.
    try testing.expectEqual(@as(?Window.Query.Filter, null), P("@web log").window);
}

test "composeTitle" {
    const testing = std.testing;
    const alloc = testing.allocator;
    const C = Window.composeTitle;

    // Unnamed window: the title is exactly the tab's, unchanged.
    {
        const got = (try C(alloc, null, "build")).?;
        defer alloc.free(got);
        try testing.expectEqualStrings("build", got);
    }

    // Named window: the name in brackets in front, the same shape a tab uses
    // for its project.
    {
        const got = (try C(alloc, "left", "build")).?;
        defer alloc.free(got);
        try testing.expectEqualStrings("[left] build", got);
    }

    // A named window with no tab title still shows its name.
    {
        const got = (try C(alloc, "left", "")).?;
        defer alloc.free(got);
        try testing.expectEqualStrings("[left]", got);
    }

    // Nothing to say at all: let GTK use its own default rather than setting
    // an empty title.
    try testing.expectEqual(@as(?[:0]const u8, null), try C(alloc, null, ""));
}
