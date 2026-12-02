package com.example.salesbatch.workflow.config;

import java.nio.charset.StandardCharsets;
import java.util.List;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.converter.HttpMessageConverter;
import org.springframework.http.converter.json.MappingJackson2HttpMessageConverter;
import org.springframework.web.multipart.MultipartResolver;
import org.springframework.web.multipart.support.StandardServletMultipartResolver;
import org.springframework.web.servlet.config.annotation.ContentNegotiationConfigurer;
import org.springframework.web.servlet.config.annotation.EnableWebMvc;
import org.springframework.web.servlet.config.annotation.PathMatchConfigurer;
import org.springframework.web.servlet.config.annotation.ResourceHandlerRegistry;
import org.springframework.web.servlet.config.annotation.ViewControllerRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

@Configuration
@EnableWebMvc
@ComponentScan(basePackages = "com.example.salesbatch.workflow.web")
public class WebConfig implements WebMvcConfigurer {

    /** Needed for POST /batches/upload; the servlet also needs a MultipartConfig (see WorkflowServer). */
    @Bean
    public MultipartResolver multipartResolver() {
        return new StandardServletMultipartResolver();
    }

    /** Swagger UI at /docs/: our index.html and openapi.json first, then the Swagger UI webjar assets. */
    @Override
    public void addResourceHandlers(ResourceHandlerRegistry registry) {
        registry.addResourceHandler("/docs/**").addResourceLocations(
                "classpath:/swagger/",
                "classpath:/META-INF/resources/webjars/swagger-ui/3.52.5/");
    }

    /**
     * Keeps Spring 4.3's URL matching: /batches/7.json is batch 7, answered in JSON. Spring 5.3 turned both
     * off by default; the settings are deprecated there and kept on purpose (card SBJ17-15, standing answer SA-6).
     */
    @Override
    @SuppressWarnings("deprecation")
    public void configurePathMatch(PathMatchConfigurer configurer) {
        configurer.setUseSuffixPatternMatch(true);
        configurer.setUseRegisteredSuffixPatternMatch(false);
    }

    @Override
    @SuppressWarnings("deprecation")
    public void configureContentNegotiation(ContentNegotiationConfigurer configurer) {
        configurer.favorPathExtension(true);
    }

    /**
     * Keeps Spring 4.3's Content-Type for JSON answers, application/json;charset=UTF-8. Spring 5.2 and later drop
     * the charset by default (card SBJ17-15, standing answer SA-6).
     */
    @Override
    public void extendMessageConverters(List<HttpMessageConverter<?>> converters) {
        for (HttpMessageConverter<?> converter : converters) {
            if (converter instanceof MappingJackson2HttpMessageConverter) {
                ((MappingJackson2HttpMessageConverter) converter).setDefaultCharset(StandardCharsets.UTF_8);
            }
        }
    }

    @Override
    public void addViewControllers(ViewControllerRegistry registry) {
        registry.addRedirectViewController("/", "/docs/index.html");
        registry.addRedirectViewController("/docs", "/docs/index.html");
    }
}
