package com.pantondata.ophiron.dq;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.boot.context.properties.ConfigurationPropertiesScan;
import org.springframework.scheduling.annotation.EnableScheduling;

/** Ophiron Data Quality: profiling the tables of databases. A prototype that stands alone (its own users and projects). */
@SpringBootApplication
@ConfigurationPropertiesScan
@EnableScheduling
public class DqApplication {

    public static void main(String[] args) throws IOException {
        OldNames.apply();
        // SQLite makes dq.db but not its folder
        String data = OldNames.env("OPHIRON_DQ_DATA");
        Files.createDirectories(Path.of(data == null || data.isBlank() ? "./data" : data));
        SpringApplication.run(DqApplication.class, args);
    }
}
