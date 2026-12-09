package com.visualpathit.account.controller;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.security.Principal;
import java.util.Arrays;
import java.util.regex.Pattern;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.lang.NonNull;
import org.springframework.stereotype.Controller;
import org.springframework.ui.Model;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestMethod;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.multipart.MultipartFile;

import com.visualpathit.account.model.User;
import com.visualpathit.account.service.UserService;

@Controller
public class FileUploadController {
	@Autowired
	private UserService userService;
	private static final Logger logger = LoggerFactory
			.getLogger(FileUploadController.class);

	/** Image names: letters, digits, '-' and '_' only, so they cannot contain path separators or "..". */
	private static final @NonNull MediaType TEXT_PLAIN = MediaType.valueOf(MediaType.TEXT_PLAIN_VALUE);

	private static final Pattern SAFE_NAME = Pattern.compile("^[A-Za-z0-9_-]{1,64}$");

	/** The first 8 bytes of every PNG file. */
	private static final byte[] PNG_SIGNATURE =
			{ (byte) 0x89, 'P', 'N', 'G', '\r', '\n', 0x1A, '\n' };

	/**
	 * Upload single file using Spring Controller
	 */
	@RequestMapping(value = { "/upload"} , method = RequestMethod.GET)
    public final String upload(final Model model) {
        return "upload";
    }

	/**
	 * Saves a PNG profile image for the signed-in user. The user always comes from
	 * the login session, never from a request parameter, so one user cannot change
	 * another user's image.
	 */
	@RequestMapping(value = "/uploadFile", method = RequestMethod.POST)
	public ResponseEntity<String> uploadFileHandler(@RequestParam("name") String name,
			@RequestParam("file") MultipartFile file, Principal principal) {

		if (principal == null) {
			return text(HttpStatus.UNAUTHORIZED, "Please sign in to upload an image.");
		}
		if (name == null || !SAFE_NAME.matcher(name).matches()) {
			return text(HttpStatus.BAD_REQUEST,
					"Image name may only contain letters, digits, '-' and '_' (max 64 characters).");
		}
		if (file == null || file.isEmpty()) {
			return text(HttpStatus.BAD_REQUEST, "You failed to upload " + name + ".png because the file was empty.");
		}

		try {
			byte[] bytes = file.getBytes();
			if (!isPng(bytes)) {
				return text(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "Only PNG images can be uploaded.");
			}

			// Creating the directory to store file
			Path dir = Paths.get(String.valueOf(System.getProperty("catalina.home")), "tmpFiles")
					.toAbsolutePath().normalize();
			Files.createDirectories(dir);

			// Defence in depth: the resolved file must stay inside the upload directory.
			Path serverFile = dir.resolve(name + ".png").normalize();
			if (!serverFile.getParent().equals(dir)) {
				return text(HttpStatus.BAD_REQUEST, "Invalid image name.");
			}

			User user = userService.findByUsername(principal.getName());
			if (user == null) {
				return text(HttpStatus.FORBIDDEN, "User not found.");
			}

			Files.write(serverFile, bytes);

			//image saving
			user.setProfileImg(name + ".png");
			user.setProfileImgPath(serverFile.toString());
			userService.save(user);

			logger.info("User {} uploaded profile image {}", principal.getName(), serverFile);
			return text(HttpStatus.OK, "You successfully uploaded file=" + name + ".png");
		} catch (IOException e) {
			logger.error("Profile image upload failed for user {}", principal.getName(), e);
			return text(HttpStatus.INTERNAL_SERVER_ERROR, "You failed to upload " + name + ".png");
		}
	}

	private static boolean isPng(byte[] bytes) {
		return bytes.length >= PNG_SIGNATURE.length
				&& Arrays.equals(Arrays.copyOf(bytes, PNG_SIGNATURE.length), PNG_SIGNATURE);
	}

	private static ResponseEntity<String> text(@NonNull HttpStatus status, String body) {
		return ResponseEntity.status(status).contentType(TEXT_PLAIN).body(body);
	}

}
