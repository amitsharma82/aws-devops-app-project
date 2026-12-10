package com.springwork.bookwork;

import java.nio.charset.StandardCharsets;
import java.util.Date;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest(properties = {
		"spring.datasource.url=jdbc:h2:mem:books;MODE=MySQL;DB_CLOSE_DELAY=-1",
		"spring.datasource.username=sa",
		"spring.datasource.password=",
		"spring.datasource.driver-class-name=org.h2.Driver",
		"app.jwt.secret=" + BookWorkApplicationTests.SECRET
})
@AutoConfigureMockMvc
class BookWorkApplicationTests {
	static final String SECRET = "test-secret-that-is-at-least-32-characters";

	@Autowired
	private MockMvc mockMvc;

	/** A token like the ones the Node API signs at login. */
	private static String bearer(int role, String secret, long expiresInMillis) throws Exception {
		JWTClaimsSet claims = new JWTClaimsSet.Builder()
				.claim("id", "64b000000000000000000001")
				.claim("role", role)
				.expirationTime(new Date(System.currentTimeMillis() + expiresInMillis))
				.build();
		SignedJWT jwt = new SignedJWT(new JWSHeader(JWSAlgorithm.HS256), claims);
		jwt.sign(new MACSigner(secret.getBytes(StandardCharsets.UTF_8)));
		return "Bearer " + jwt.serialize();
	}

	private static String user() throws Exception {
		return bearer(0, SECRET, 60_000);
	}

	private static String admin() throws Exception {
		return bearer(1, SECRET, 60_000);
	}

	@Test
	void contextLoads() {
	}

	@Test
	void healthEndpointsReportApplicationAndDatabaseState() throws Exception {
		mockMvc.perform(get("/health/live"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.status").value("UP"));

		mockMvc.perform(get("/health/ready"))
				.andExpect(status().isOk())
				.andExpect(jsonPath("$.status").value("UP"));
	}

	@Test
	void createBookWithoutPublishedFieldAsTheUiSendsIt() throws Exception {
		mockMvc.perform(post("/webapi/books")
				.header("Authorization", user())
				.contentType(MediaType.APPLICATION_JSON)
				.content("{\"title\":\"t\",\"author\":\"a\",\"publisher\":\"p\"}"))
				.andExpect(status().isCreated())
				.andExpect(jsonPath("$.title").value("t"))
				.andExpect(jsonPath("$.published").value(false));
	}

	@Test
	void deletingAMissingBookReturnsNotFound() throws Exception {
		mockMvc.perform(delete("/webapi/books/999999").header("Authorization", admin()))
				.andExpect(status().isNotFound());
	}

	@Test
	void readingBooksIsPublicEvenWithTheUisLoggedOutHeader() throws Exception {
		// Logged out, the UI's interceptor sends "Bearer null".
		mockMvc.perform(get("/webapi/books/published").header("Authorization", "Bearer null"))
				.andExpect(status().is2xxSuccessful());
		mockMvc.perform(get("/webapi/books"))
				.andExpect(status().is2xxSuccessful());
	}

	@Test
	void creatingABookNeedsAValidToken() throws Exception {
		String body = "{\"title\":\"t\",\"author\":\"a\",\"publisher\":\"p\"}";
		mockMvc.perform(post("/webapi/books").contentType(MediaType.APPLICATION_JSON).content(body))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(post("/webapi/books").header("Authorization", bearer(0, "another-secret-that-is-32-characters-long", 60_000))
				.contentType(MediaType.APPLICATION_JSON).content(body))
				.andExpect(status().isUnauthorized());
		mockMvc.perform(post("/webapi/books").header("Authorization", bearer(0, SECRET, -60_000))
				.contentType(MediaType.APPLICATION_JSON).content(body))
				.andExpect(status().isUnauthorized());
	}

	@Test
	void updatingAndDeletingNeedAnAdmin() throws Exception {
		String body = "{\"title\":\"t\",\"author\":\"a\",\"publisher\":\"p\",\"published\":true}";
		mockMvc.perform(delete("/webapi/books").header("Authorization", user()))
				.andExpect(status().isForbidden());
		mockMvc.perform(delete("/webapi/books/1").header("Authorization", user()))
				.andExpect(status().isForbidden());
		mockMvc.perform(put("/webapi/books/1").header("Authorization", user())
				.contentType(MediaType.APPLICATION_JSON).content(body))
				.andExpect(status().isForbidden());
		mockMvc.perform(delete("/webapi/books"))
				.andExpect(status().isUnauthorized());
	}

}
