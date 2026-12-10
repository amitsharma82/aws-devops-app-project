package com.springwork.bookwork.security;

import java.nio.charset.StandardCharsets;
import java.util.Date;
import java.util.Optional;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import com.nimbusds.jose.JOSEException;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.crypto.MACVerifier;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;

/**
 * Verifies the HS256 tokens that the Node API issues at /api/user/login.
 * Both services share JWT_SECRET.
 */
@Component
public class JwtVerifier {

	/** The caller a valid token belongs to. role 1 is an admin. */
	public record Caller(String userId, int role) {
		public boolean isAdmin() {
			return role == 1;
		}
	}

	private final MACVerifier verifier;

	public JwtVerifier(@Value("${app.jwt.secret}") String secret) throws JOSEException {
		byte[] key = secret.getBytes(StandardCharsets.UTF_8);
		if (key.length < 32) {
			throw new IllegalStateException("JWT_SECRET must be at least 32 characters long");
		}
		this.verifier = new MACVerifier(key);
	}

	/** Returns the caller for a valid, unexpired HS256 token, or empty. */
	public Optional<Caller> verify(String token) {
		try {
			SignedJWT jwt = SignedJWT.parse(token);
			if (!JWSAlgorithm.HS256.equals(jwt.getHeader().getAlgorithm()) || !jwt.verify(verifier)) {
				return Optional.empty();
			}
			JWTClaimsSet claims = jwt.getJWTClaimsSet();
			Date expiry = claims.getExpirationTime();
			if (expiry == null || expiry.before(new Date())) {
				return Optional.empty();
			}
			String userId = claims.getStringClaim("id");
			Long role = claims.getLongClaim("role");
			if (userId == null) {
				return Optional.empty();
			}
			return Optional.of(new Caller(userId, role == null ? 0 : role.intValue()));
		} catch (Exception e) {
			return Optional.empty();
		}
	}
}
