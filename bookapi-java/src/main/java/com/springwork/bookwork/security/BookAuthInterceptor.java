package com.springwork.bookwork.security;

import java.util.Optional;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

/**
 * Access rules for /webapi/**:
 * reading books is public, creating one needs a logged-in user,
 * and updating or deleting needs an admin.
 */
@Component
public class BookAuthInterceptor implements HandlerInterceptor {

	private final JwtVerifier jwtVerifier;

	public BookAuthInterceptor(JwtVerifier jwtVerifier) {
		this.jwtVerifier = jwtVerifier;
	}

	@Override
	public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) {
		String method = request.getMethod();
		if ("GET".equals(method) || "HEAD".equals(method) || "OPTIONS".equals(method)) {
			return true;
		}

		Optional<JwtVerifier.Caller> caller = bearerToken(request).flatMap(jwtVerifier::verify);
		if (caller.isEmpty()) {
			response.setStatus(HttpStatus.UNAUTHORIZED.value());
			return false;
		}
		if (!"POST".equals(method) && !caller.get().isAdmin()) {
			response.setStatus(HttpStatus.FORBIDDEN.value());
			return false;
		}
		return true;
	}

	private static Optional<String> bearerToken(HttpServletRequest request) {
		String header = request.getHeader("Authorization");
		if (header == null || !header.startsWith("Bearer ")) {
			return Optional.empty();
		}
		return Optional.of(header.substring("Bearer ".length()).trim());
	}
}
