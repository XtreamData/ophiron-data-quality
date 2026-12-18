package com.pantondata.ophiron.dq;

import java.util.Map;
import java.util.TreeMap;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Ophiron was called Talaxia before 0.8.0. Its settings were TALAXIA_..., now OPHIRON_...: a setting still under its
 * old name keeps working (until 202712-GA) and the log says which new name to use. scripts/update.sh renames them in
 * .env, so this matters only for a server started some other way.
 */
public final class OldNames {

    private static final Logger log = LoggerFactory.getLogger(OldNames.class);
    static final String OLD = "TALAXIA_";
    static final String NEW = "OPHIRON_";

    private OldNames() {}

    /** The new-named settings to add: OPHIRON_X for every TALAXIA_X that has no OPHIRON_X (values never logged). */
    static Map<String, String> missingNewNames(Map<String, String> env) {
        Map<String, String> add = new TreeMap<>();
        env.forEach((name, value) -> {
            if (name.startsWith(OLD)) {
                String renamed = NEW + name.substring(OLD.length());
                String current = env.get(renamed);
                if ((current == null || current.isBlank()) && value != null && !value.isBlank()) add.put(renamed, value);
            }
        });
        return add;
    }

    /** At startup: old-named settings become system properties under their new names, which the settings read too. */
    public static void apply() {
        missingNewNames(System.getenv()).forEach((name, value) -> {
            if (System.getProperty(name) == null) {
                System.setProperty(name, value);
                log.warn("The setting {}{} has its old name: rename it to {} (the old name works until 202712-GA)",
                        OLD, name.substring(NEW.length()), name);
            }
        });
    }

    /** An environment variable by its new name, else by its old name (applied above). */
    public static String env(String name) {
        String v = System.getenv(name);
        if ((v == null || v.isBlank()) && name.startsWith(NEW)) v = System.getProperty(name);
        return v;
    }
}
