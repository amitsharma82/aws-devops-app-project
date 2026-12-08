package com.visualpathit.account.security;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.event.EventListener;
import org.springframework.security.authentication.event.AbstractAuthenticationFailureEvent;
import org.springframework.security.authentication.event.AuthenticationSuccessEvent;
import org.springframework.security.core.Authentication;
import org.springframework.security.web.authentication.WebAuthenticationDetails;
import org.springframework.stereotype.Component;

/**
 * Writes an audit line for every sign-in attempt, so repeated failures
 * (e.g. password guessing) show up in the logs. Passwords are never logged.
 */
@Component
public class AuthenticationAuditListener {

    private static final Logger audit = LoggerFactory.getLogger("SECURITY_AUDIT");

    @EventListener
    public void onFailure(AbstractAuthenticationFailureEvent event) {
        audit.warn("Login FAILED user={} ip={} reason={}",
                username(event.getAuthentication()), remoteAddress(event.getAuthentication()),
                event.getException().getClass().getSimpleName());
    }

    @EventListener
    public void onSuccess(AuthenticationSuccessEvent event) {
        audit.info("Login OK user={} ip={}",
                username(event.getAuthentication()), remoteAddress(event.getAuthentication()));
    }

    /** Strips line breaks so a crafted username cannot forge extra log lines. */
    private static String username(Authentication authentication) {
        String name = authentication == null ? null : authentication.getName();
        return name == null ? "?" : name.replaceAll("[\\r\\n\\t]", "_");
    }

    private static String remoteAddress(Authentication authentication) {
        if (authentication != null && authentication.getDetails() instanceof WebAuthenticationDetails details) {
            return details.getRemoteAddress();
        }
        return "?";
    }
}
