package com.springwork.bookwork.security;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

@Configuration
public class WebSecurityConfig implements WebMvcConfigurer {

	private final BookAuthInterceptor bookAuthInterceptor;

	public WebSecurityConfig(BookAuthInterceptor bookAuthInterceptor) {
		this.bookAuthInterceptor = bookAuthInterceptor;
	}

	@Override
	public void addInterceptors(InterceptorRegistry registry) {
		registry.addInterceptor(bookAuthInterceptor).addPathPatterns("/webapi/**");
	}
}
