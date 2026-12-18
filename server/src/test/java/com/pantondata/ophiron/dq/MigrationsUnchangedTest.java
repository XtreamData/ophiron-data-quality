package com.pantondata.ophiron.dq;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.InputStream;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Map;
import org.junit.jupiter.api.Test;

/**
 * A released migration must never change, not even a comment: Flyway checks each one's checksum at startup and refuses
 * to start an installation whose migrations differ from what it ran. A change goes in a new migration (V9, ...).
 */
class MigrationsUnchangedTest {

    private static final Map<String, String> RELEASED = Map.of(
            "V1__foundation.sql", "0e33b5ebd8928d5bcc844f9b2c0cef350c8566f9d0525dcd6245a4a2553df146",
            "V2__analyses.sql", "e06e7f6f74e6f4e8c2feed8d19878f694878f69e9eccae073adce01501d5ecec",
            "V3__patterns.sql", "bd216aae5554648e331290080d6b9dd7fb6b51f417bd63350c0af0b68a888e62",
            "V4__kinds.sql", "76ce103e16cd18d5d167bc733cb255782cf1ca256741d69ec064803b4dc6d5cf",
            "V5__match_groups.sql", "018cfd7671033e2e24887d7b3e0b1515f1642dac98cdf4468a411291224fdc1d",
            "V6__value_extra.sql", "92291696d00b9383d18ee0e9c26c548bc46237ec2980d215e7b3bc51011dc595",
            "V7__rules.sql", "f50d2f92b6978d2878dd442f96eaf07b55e9bfed0ab211c78886ce5db487cf02",
            "V8__analysis_kinds.sql", "f665d4a937aa61596b05d9466a6ca9e43df234bd8b1f9a4387629b68b3ec75da");

    @Test
    void releasedMigrationsAreAsReleased() throws Exception {
        for (var e : RELEASED.entrySet()) {
            try (InputStream in = getClass().getResourceAsStream("/db/migration/" + e.getKey())) {
                assertThat(in).as(e.getKey()).isNotNull();
                String sha = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(in.readAllBytes()));
                assertThat(sha).as(e.getKey() + " changed: put the change in a new migration").isEqualTo(e.getValue());
            }
        }
    }
}
