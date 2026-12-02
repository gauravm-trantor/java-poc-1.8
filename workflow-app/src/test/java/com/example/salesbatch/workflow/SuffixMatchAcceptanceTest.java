package com.example.salesbatch.workflow;

import static org.junit.Assert.assertEquals;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Collections;

import org.junit.Before;
import org.junit.BeforeClass;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationContext;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.mock.web.MockServletContext;
import org.springframework.test.context.ContextConfiguration;
import org.springframework.test.context.junit4.SpringJUnit4ClassRunner;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.support.AnnotationConfigWebApplicationContext;

import com.example.salesbatch.workflow.config.AppConfig;
import com.example.salesbatch.workflow.config.WebConfig;
import com.example.salesbatch.workflow.service.BatchService;

/**
 * SBJ17-15, the person's decision of 2026-12-02 (standing answer SA-6): no behaviour change in URL matching.
 * GET /batches/7.json answers exactly as GET /batches/7, and JSON answers keep their charset, before and after
 * the Spring move.
 * Goes through WebConfig, as WorkflowServer builds the MVC context, so the app's own path matching is tested.
 */
@RunWith(SpringJUnit4ClassRunner.class)
@ContextConfiguration(classes = {AppConfig.class, TestInfraConfig.class})
public class SuffixMatchAcceptanceTest {

    @BeforeClass
    public static void reportDirectory() throws Exception {
        System.setProperty("report.dir", Files.createDirectories(
                java.nio.file.Paths.get(System.getProperty("java.io.tmpdir"), "sales-batch-test-reports")).toString());
    }

    @Autowired ApplicationContext root;
    @Autowired BatchService batchService;
    private MockMvc mvc;

    @Before
    public void setUp() {
        TestInfraConfig.failSpark = false;
        AnnotationConfigWebApplicationContext web = new AnnotationConfigWebApplicationContext();
        web.setParent(root);
        web.setServletContext(new MockServletContext());
        web.register(WebConfig.class);
        web.refresh();
        mvc = MockMvcBuilders.webAppContextSetup(web).build();
    }

    @Test
    public void AC4_batchWithJsonSuffixAnswersAsTheBatch() throws Exception {
        Path csv = Files.createTempFile("sales-suffix", ".csv");
        Files.write(csv, Collections.singletonList("S1,P1,APAC,2,3.00"), StandardCharsets.UTF_8);
        String id = batchService.start(csv.toString(), "20261202");
        Await.status(batchService, id, "WAITING_APPROVAL");

        MockHttpServletResponse plain = mvc.perform(get("/batches/" + id)).andReturn().getResponse();
        MockHttpServletResponse suffixed = mvc.perform(get("/batches/" + id + ".json")).andReturn().getResponse();

        assertEquals("plain request status", 200, plain.getStatus());
        assertEquals("status code", plain.getStatus(), suffixed.getStatus());
        assertEquals("content type", plain.getContentType(), suffixed.getContentType());
        assertEquals("body", plain.getContentAsString(), suffixed.getContentAsString());
    }

    /** Spring 4.3 answered JSON as application/json;charset=UTF-8; Spring 5.2 and later drop the charset by default. */
    @Test
    public void AC4_jsonAnswersKeepTheirUtf8Charset() throws Exception {
        MockHttpServletResponse ok = mvc.perform(get("/data/raw").param("date", "20990101")).andReturn().getResponse();
        MockHttpServletResponse bad = mvc.perform(get("/data/agg").param("date", "2026-12-01")).andReturn().getResponse();

        assertEquals("200 status", 200, ok.getStatus());
        assertEquals("200 content type", "application/json;charset=UTF-8", ok.getContentType());
        assertEquals("400 status", 400, bad.getStatus());
        assertEquals("400 content type", "application/json;charset=UTF-8", bad.getContentType());
    }

    @Test
    public void AC4_unknownBatchWithJsonSuffixIs404AsWithout() throws Exception {
        assertEquals(404, mvc.perform(get("/batches/nope")).andReturn().getResponse().getStatus());
        assertEquals(404, mvc.perform(get("/batches/nope.json")).andReturn().getResponse().getStatus());
    }
}
