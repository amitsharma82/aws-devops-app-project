package com.visualpathit.account.modelTest;

import org.junit.jupiter.api.Assertions;

import java.util.HashSet;
import java.util.Set;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import com.visualpathit.account.model.Role;
import com.visualpathit.account.model.User;

/** {@author imrant} !*/
public class UserTest {
	
	public static final Long EXPECTED_ID = 1L;
	public static final int EXPECTED_SIZE = 1;
    public static final String EXPECTED_USERNAME = "Wahidkhan74";
    public static final String EXPECTED_PASSWD = "Wahidkhan74";
    public static final String EXPECTED_USEREMAIL = "XXXXX@gmail.com";
    private User user;
    @BeforeEach
    public void setUp() throws Exception {
    	   	
    	Role role = new Role();
    	role.setId(1L);
        role.setName("Admin");
        Set<Role> roles = new HashSet<Role>();    	
        roles.add(role); 
    	
        user = new User();
        user.setId(1L);
        user.setUsername("Wahidkhan74");
        user.setPassword("Wahidkhan74");
        user.setUserEmail("XXXXX@gmail.com");
        user.setRoles(roles);
    }

    @AfterEach
    public void tearDown() throws Exception {
        System.out.println("Test Completed");

    }

    @Test
    public void testUserDetailsHappyFlow() throws Exception {
    	Assertions.assertEquals(EXPECTED_ID, user.getId());
        Assertions.assertEquals(EXPECTED_USERNAME, user.getUsername());
        Assertions.assertEquals(EXPECTED_PASSWD, user.getPassword());
        Assertions.assertEquals(EXPECTED_USEREMAIL, user.getUserEmail());
        Assertions.assertEquals(EXPECTED_SIZE,user.getRoles().size());

    }
}