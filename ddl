package com.fincore.CommunicationService.client;

import com.fincore.CommunicationService.exception.CommunicationExceptions.VendorDeliveryException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.core.io.Resource;
import org.springframework.http.HttpStatusCode;
import org.springframework.http.MediaType;
import org.springframework.http.StreamingHttpOutputMessage;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import tools.jackson.core.JacksonException;
import tools.jackson.core.JsonEncoding;
import tools.jackson.core.JsonGenerator;
import tools.jackson.core.ObjectWriteContext;
import tools.jackson.core.json.JsonFactory;

import java.io.*;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * <p>Email Vendor Gateway.</p>
 *
 * @author SHUBHANKAR, ANANDI
 * @since 2026-08-04
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class EmailGatewayClient {

    private final RestClient restClient;
    private final JsonFactory jsonFactory = JsonFactory.builder().build();

    /**
     * Streams the email and optional attachment to the vendor.
     */
    public int sendEmail(Map<String, Object> emailRequest, List<Resource> attachments) {
        try {
            String apiUrl = (String) emailRequest.get("url");
            String apiKey = (String) emailRequest.get("api_key");

            if (attachments != null) {
                        for (Resource file : attachments) {
                            multipartBody.add("attachments", file); // match your vendor API's part name
                        }
                    }

            //execute non blocking request
            HttpStatusCode status = restClient.post()
                    .uri(apiUrl)
                    .header("api_key", apiKey)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(buildBody(emailRequest,attachment))
                    .retrieve()
                    .toBodilessEntity()
                    .getStatusCode();

            int responseCode = status.value();
            log.info("Vendor Email API responded with HTTP {}", responseCode);

            return responseCode;

        } catch (JacksonException e) {
            log.error("JSON Streaming failed: {}", e.getMessage());
            throw new RuntimeException(e.getMessage());
        } catch (RestClientException e) {
            log.error("Network I/O Exception calling Email Vendor API: {}", e.getMessage());
            throw new VendorDeliveryException("Network communication with Email Vendor failed", e);
        }
    }

    /**
     * V1021256
     * Chunked JSON constructor for streaming request payload.
     */
    private StreamingHttpOutputMessage.Body buildBody(Map<String, Object> emailRequest, Resource attachment) throws JacksonException {
        return outputStream -> {
            try (JsonGenerator jsonGenerator = jsonFactory.createGenerator(ObjectWriteContext.empty(), outputStream, JsonEncoding.UTF8);
            ) {
                // --- "JSON START" ---
                jsonGenerator.writeStartObject();

                // --- "from" ---
                jsonGenerator.writeObjectPropertyStart("from");
                jsonGenerator.writeStringProperty("email", (String) emailRequest.get("senderId"));
                jsonGenerator.writeStringProperty("name", "FINCORE");
                jsonGenerator.writeEndObject();

                // --- "subject" ---
                jsonGenerator.writeStringProperty("subject", (String) emailRequest.get("subject"));

                // --- "content" ---
                jsonGenerator.writeName("content");
                jsonGenerator.writeStartArray();
                jsonGenerator.writeStartObject();
                jsonGenerator.writeStringProperty("type", "html");
                jsonGenerator.writeStringProperty("value", (String) emailRequest.get("emailBody"));
                jsonGenerator.writeEndObject();
                jsonGenerator.writeEndArray();

                // --- "personalizations" ---
                jsonGenerator.writeName("personalizations");
                jsonGenerator.writeStartArray();
                jsonGenerator.writeStartObject();

                if (emailRequest.containsKey("toEmail")) {
                    jsonGenerator.writeName("to");
                    jsonGenerator.writeStartArray();
                    jsonGenerator.writeStartObject();
                    jsonGenerator.writeStringProperty("email", (String) emailRequest.get("toEmail"));
                    jsonGenerator.writeEndObject();
                    jsonGenerator.writeEndArray();
                }

                if (emailRequest.containsKey("bccEmails")) {
                    @SuppressWarnings("unchecked")
                    List<String> bccEmails = (List<String>) emailRequest.get("bccEmails");
                    jsonGenerator.writeName("bcc");
                    jsonGenerator.writeStartArray();
                    for (String email : bccEmails) {
                        jsonGenerator.writeStartObject();
                        jsonGenerator.writeStringProperty("email", email);
                        jsonGenerator.writeEndObject();
                    }
                    jsonGenerator.writeEndArray();
                }

                if (emailRequest.containsKey("ccToEmail")) {
                    jsonGenerator.writeName("cc");
                    jsonGenerator.writeStartArray();
                    jsonGenerator.writeStartObject();
                    jsonGenerator.writeStringProperty("email", (String) emailRequest.get("ccToEmail"));
                    jsonGenerator.writeEndObject();
                    jsonGenerator.writeEndArray();
                }
                jsonGenerator.writeEndObject(); // personalizations[0]
                jsonGenerator.writeEndArray();  // personalizations

                // --- "settings" ---
                jsonGenerator.writeObjectPropertyStart("settings");
                jsonGenerator.writeBooleanProperty("open_track", true);
                jsonGenerator.writeBooleanProperty("click_track", true);
                jsonGenerator.writeBooleanProperty("unsubscribe_track", true);
                jsonGenerator.writeEndObject();

                // --- "attachments" ---
                if (attachment != null) {
                    InputStream fileInputStream = attachment.getInputStream();
                    jsonGenerator.writeName("attachments");
                    jsonGenerator.writeStartArray();
                    jsonGenerator.writeStartObject();
                    jsonGenerator.writeStringProperty("name","attachment_" + UUID.randomUUID().toString() + ".zip");
                    jsonGenerator.writeName("content");
                    jsonGenerator.writeBinary(fileInputStream, -1); // streams base64 in chunks
                    jsonGenerator.writeEndObject();
                    jsonGenerator.writeEndArray();
                    fileInputStream.close();
                }

                // --- "JSON END" ---
                jsonGenerator.writeEndObject();
                jsonGenerator.flush();
            }
        };
    }


}
