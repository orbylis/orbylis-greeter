/*
 * SPDX-License-Identifier: GPL-2.0-or-later
 * SPDX-FileCopyrightText: 2026 Orbylis Desktop
 */

/*
 * The login screen an account with a screen time limit is taken to when it locks, on a terminal of its own. The Family
 * service (orbylis-family) writes down who waits; only they are offered here, and signing in goes back to the session
 * they left instead of starting another.
 */
namespace Greeter.Resume {
    public const string FILE = "/run/orbylis-family/switch";

    /* The account waiting for this screen, or null on every other one */
    public string? waiting_user (string path = FILE) {
        var keys = new KeyFile ();
        try {
            keys.load_from_file (path, KeyFileFlags.NONE);
            return keys.get_string ("switch", "vt") == Environment.get_variable ("XDG_VTNR")
                ? keys.get_string ("switch", "user") : null;
        } catch (Error e) {
            debug ("%s", e.message);
            return null;
        }
    }
}
