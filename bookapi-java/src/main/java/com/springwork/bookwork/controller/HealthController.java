package com.springwork.bookwork.controller;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.Collections;
import java.util.Map;

import javax.sql.DataSource;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/health")
public class HealthController {
	private static final Logger logger = LoggerFactory.getLogger(HealthController.class);
	private final DataSource dataSource;

	public HealthController(DataSource dataSource) {
		this.dataSource = dataSource;
	}

	@GetMapping("/live")
	public Map<String, String> liveness() {
		return Collections.singletonMap("status", "UP");
	}

	@GetMapping("/ready")
	public ResponseEntity<Map<String, String>> readiness() {
		try (Connection connection = dataSource.getConnection()) {
			if (connection.isValid(2)) {
				return ResponseEntity.ok(Collections.singletonMap("status", "UP"));
			}
		} catch (SQLException error) {
			logger.warn("Database readiness check failed", error);
		}
		return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE)
				.body(Collections.singletonMap("status", "DOWN"));
	}
}
