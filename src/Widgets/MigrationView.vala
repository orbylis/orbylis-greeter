/*
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: 2026 Orbylis Desktop Project
 */

/* Takes the password's place while the home folder is moved to its new format (os-image ADR 0028), or while a person's
 * files and settings are moved over from Oculus Desktop (docs ADR 0059) */
public class Greeter.MigrationView : Gtk.Box {
    /* "retry" or "skip" to a question about the home folder, or the password asked for on the way to Orbylis */
    public signal void answered (string answer);
    public signal void dismissed ();

    /* Stopped partway: the screen stays until the person chooses what to do */
    public bool failed { get; private set; default = false; }

    // Moving over from Oculus Desktop: its progress counts steps, not bytes
    private bool desktop = false;
    private Gtk.Box password_box;
    private Greeter.PasswordEntry password_entry;

    private Gtk.Label keep_label;
    private Gtk.Box buttons;
    private Gtk.Button skip_button;
    private Gtk.Button retry_button;
    private Gtk.Button restart_button;
    private uint retry_id = 0;
    private Gtk.Label title_label;
    private Gtk.Label detail_label;
    private Gtk.ProgressBar progress_bar;
    private Gtk.Label amount_label;

    private uint pulse_id = 0;
    private int64 started_at = 0;
    private uint64 started_done = 0;
    private int announced_tenth = -1;

    construct {
        orientation = VERTICAL;
        spacing = 6;

        title_label = new Gtk.Label (_("Migrating your files")) {
            wrap = true,
            justify = CENTER
        };
        title_label.add_css_class (Granite.STYLE_CLASS_H3_LABEL);

        detail_label = new Gtk.Label (_("A one-time change to how your home folder is stored.")) {
            wrap = true,
            justify = CENTER,
            max_width_chars = 30
        };

        progress_bar = new Gtk.ProgressBar () {
            margin_top = 6,
            show_text = true
        };
        progress_bar.update_property (Gtk.AccessibleProperty.LABEL, _("Migrating your files"), -1);

        amount_label = new Gtk.Label ("") {
            wrap = true,
            justify = CENTER,
            max_width_chars = 30
        };
        amount_label.add_css_class (Granite.CssClass.DIM);

        keep_label = new Gtk.Label (_("Keep this computer plugged in and turned on.")) {
            wrap = true,
            justify = CENTER,
            max_width_chars = 30,
            margin_top = 6
        };

        skip_button = new Gtk.Button.with_label (_("Sign In Without Migrating"));
        retry_button = new Gtk.Button.with_label (_("Try Again"));
        retry_button.add_css_class (Granite.CssClass.SUGGESTED);
        restart_button = new Gtk.Button.with_label (_("Restart"));
        buttons = new Gtk.Box (VERTICAL, 6) {
            halign = CENTER,
            margin_top = 6,
            visible = false
        };
        buttons.append (retry_button);
        buttons.append (skip_button);
        buttons.append (restart_button);

        skip_button.clicked.connect (() => answer ("skip"));
        retry_button.clicked.connect (() => {
            if (failed) {
                reset ();
                dismissed ();
            } else {
                answer ("retry");
            }
        });
        restart_button.clicked.connect (() => restart.begin ());

        password_entry = new Greeter.PasswordEntry () {
            secondary_icon_tooltip_text = _("Continue")
        };
        var continue_button = new Gtk.Button.with_label (_("Continue"));
        continue_button.add_css_class (Granite.CssClass.SUGGESTED);
        var later_button = new Gtk.Button.with_label (_("Not Now"));
        var choices = new Gtk.Box (HORIZONTAL, 6) {
            halign = CENTER,
            homogeneous = true
        };
        choices.append (later_button);
        choices.append (continue_button);
        password_box = new Gtk.Box (VERTICAL, 12) {
            margin_top = 6,
            visible = false
        };
        password_box.append (password_entry);
        password_box.append (choices);

        password_entry.activate.connect (send_password);
        continue_button.clicked.connect (send_password);
        later_button.clicked.connect (() => send (""));

        append (title_label);
        append (detail_label);
        append (progress_bar);
        append (amount_label);
        append (keep_label);
        append (password_box);
        append (buttons);
    }

    private void answer (string text) {
        stop_retrying ();
        show_progress ();
        answered (text);
    }

    private void send_password () {
        if (password_entry.text != "") {
            send (password_entry.text);
        }
    }

    private void send (string typed) {
        // The entry owns what was typed, and clearing it frees that
        var password = typed.dup ();
        password_entry.text = "";
        answer (password);
    }

    private void stop_retrying () {
        if (retry_id != 0) {
            Source.remove (retry_id);
            retry_id = 0;
        }
    }

    private async void restart () {
        try {
            var bus = yield Bus.get (BusType.SYSTEM);
            yield bus.call ("org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager",
                            "Reboot", new Variant ("(b)", true), null, DBusCallFlags.NONE, -1);
        } catch (Error e) {
            warning ("Unable to restart: %s", e.message);
        }
    }

    private void show_progress () {
        describe ();
        password_box.visible = false;
        progress_bar.visible = true;
        amount_label.visible = true;
        keep_label.visible = true;
        buttons.visible = false;
    }

    private void describe () {
        title_label.label = desktop ? _("Moving to Orbylis") : _("Migrating your files");
        detail_label.label = desktop
            ? _("A one-time move of your files and settings to their new names.")
            : _("A one-time change to how your home folder is stored.");
        progress_bar.update_property (Gtk.AccessibleProperty.LABEL, title_label.label, -1);
    }

    private void ask_password () {
        show_choice (_("Enter your password to finish moving"),
                     _("Your saved passwords are locked with it, and signing in another way does not open them."),
                     false, false, false);
        buttons.visible = false;
        password_box.visible = true;
        // Once the card shows this page
        Idle.add (() => {
            password_entry.grab_focus ();
            return Source.REMOVE;
        });
    }

    /* A screen with no progress to show, only something to read and choose */
    private void show_choice (string title, string detail, bool skip, bool retry, bool can_restart) {
        stop_pulse ();
        title_label.label = title;
        detail_label.label = detail;
        progress_bar.visible = false;
        amount_label.visible = false;
        keep_label.visible = false;
        password_box.visible = false;
        skip_button.visible = skip;
        retry_button.visible = retry;
        restart_button.visible = can_restart;
        buttons.visible = true;
        announce (title, Gtk.AccessibleAnnouncementPriority.MEDIUM);
    }

    public void update (string message) {
        var status = message;
        if (status.has_prefix ("desktop ")) {
            desktop = true;
            status = status.substring ("desktop ".length);
        }

        var words = status.split (" ");
        stop_retrying ();

        if (desktop && status == "ask password") {
            ask_password ();
            return;
        }

        if (words[0] == "failed") {
            failed = true;
            show_choice (_("Migration stopped. Your files are safe."), status.substring ("failed ".length), false, true, true);
            return;
        }

        if (status == "ask battery") {
            show_choice (_("Plug in your computer to continue"), _("Your files have not been touched."), true, false, false);
            // It starts by itself once the charger is in
            retry_id = Timeout.add_seconds (5, () => {
                retry_id = 0;
                answered ("retry");
                return Source.REMOVE;
            });
            return;
        }

        if (words.length == 3 && words[0] == "ask" && words[1] == "space") {
            /// Translators: for example "Free up at least 2.1 GB to migrate"
            var title = _("Free up at least %s to migrate").printf (format_size (uint64.parse (words[2])));
            show_choice (title, _("Sign in, remove files you do not need, then sign in again later."), true, true, false);
            return;
        }

        show_progress ();
        if (words.length == 3 && words[0] == "progress") {
            set_progress (uint64.parse (words[1]), uint64.parse (words[2]));
        } else if (words.length == 2 && words[0] == "state") {
            switch (words[1]) {
                case "resuming":
                    detail_label.label = _("Picking up where it left off.");
                    pulse (_("Getting ready…"));
                    break;
                case "finishing":
                    pulse (_("Finishing up…"));
                    break;
                default:
                    pulse (_("Getting ready…"));
                    break;
            }
        }
    }

    public void focus_retry () {
        retry_button.grab_focus ();
    }

    public void reset () {
        stop_pulse ();
        stop_retrying ();
        failed = false;
        desktop = false;
        password_entry.text = "";
        show_progress ();
        started_at = 0;
        announced_tenth = -1;
        progress_bar.fraction = 0;
        amount_label.label = "";
    }

    private void pulse (string text) {
        progress_bar.show_text = false;
        amount_label.label = text;
        if (pulse_id == 0) {
            pulse_id = Timeout.add (100, () => {
                progress_bar.pulse ();
                return Source.CONTINUE;
            });
        }
    }

    private void stop_pulse () {
        if (pulse_id != 0) {
            Source.remove (pulse_id);
            pulse_id = 0;
        }

        progress_bar.show_text = true;
    }

    private void set_progress (uint64 done, uint64 total) {
        if (total == 0) {
            return;
        }

        stop_pulse ();
        var fraction = double.min (1, (double) done / total);
        progress_bar.fraction = fraction;
        /// Translators: percentage of the files moved so far
        progress_bar.text = _("%d%%").printf ((int) (fraction * 100));

        if (desktop) {
            amount_label.label = "";
            announce_tenth (fraction);
            return;
        }

        var now = get_monotonic_time ();
        if (started_at == 0) {
            started_at = now;
            started_done = done;
        }

        /// Translators: for example "108.0 GB of 200.0 GB"
        var text = _("%s of %s").printf (format_size (done), format_size (total));

        // No estimate until there is enough of a rate to base one on
        var elapsed = (now - started_at) / 1000000.0;
        if (elapsed >= 10 && done > started_done && done < total) {
            var seconds = (total - done) / ((done - started_done) / elapsed);
            var minutes = (ulong) (seconds / 60) + 1;
            text += "\n" + ngettext ("About %lu minute left", "About %lu minutes left", minutes).printf (minutes);
        }

        amount_label.label = text;
        announce_tenth (fraction);
    }

    private void announce_tenth (double fraction) {
        var tenth = (int) (fraction * 10);
        if (tenth != announced_tenth) {
            announced_tenth = tenth;
            announce (progress_bar.text, Gtk.AccessibleAnnouncementPriority.LOW);
        }
    }
}
