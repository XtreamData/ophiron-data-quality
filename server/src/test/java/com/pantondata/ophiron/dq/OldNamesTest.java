package com.pantondata.ophiron.dq;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.Map;
import org.junit.jupiter.api.Test;

class OldNamesTest {

    @Test
    void oldNamesBecomeNewOnesUnlessTheNewOneIsSet() {
        Map<String, String> env = Map.of(
                "TALAXIA_DQ_TOKEN", "abc",                      // only the old name: taken
                "TALAXIA_DQ_ADMIN_PASSWORD", "old",             // the new name is set: the new one counts
                "OPHIRON_DQ_ADMIN_PASSWORD", "new",
                "TALAXIA_DQ_SECRET_KEY", "",                    // empty: nothing
                "PATH", "/usr/bin");
        assertThat(OldNames.missingNewNames(env)).containsExactly(Map.entry("OPHIRON_DQ_TOKEN", "abc"));
    }
}
