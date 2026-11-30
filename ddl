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

import java.io.InputStream;
import java.util.Collections;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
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
     * Existing single-attachment entry point (kept intact for sendEmail / sendBulkEmail).
     */
    public int sendEmail(Map<String, Object> emailRequest, Resource attachment) {
        List<Resource> attachments = attachment != null
                ? List.of(attachment)
                : Collections.emptyList();
        return sendEmail(emailRequest, attachments);
    }

    /**
     * Streams the email and optional multiple attachments to the vendor as chunked JSON.
     */
    public int sendEmail(Map<String, Object> emailRequest, List<Resource> attachments) {
        try {
            String apiUrl = (String) emailRequest.get("url");
            String apiKey = (String) emailRequest.get("api_key");

            List<Resource> validAttachments = attachments == null
                    ? Collections.emptyList()
                    : attachments.stream().filter(Objects::nonNull).toList();

            HttpStatusCode status = restClient.post()
                    .uri(apiUrl)
                    .header("api_key", apiKey)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(buildBody(emailRequest, validAttachments))
                    .retrieve()
                    .toBodilessEntity()
                    .getStatusCode();

            int responseCode = status.value();
            log.info("Vendor Email API responded with HTTP {}", responseCode);

            return responseCode;

        } catch (JacksonException e) {
            log.error("JSON Streaming failed: {}", e.getMessage());
            throw new RuntimeException(e.getMessage(), e);
        } catch (RestClientException e) {
            log.error("Network I/O Exception calling Email Vendor API: {}", e.getMessage());
            throw new VendorDeliveryException("Network communication with Email Vendor failed", e);
        }
    }

    /**
     * V1021256
     * Chunked JSON constructor for streaming request payload.
     */
    private StreamingHttpOutputMessage.Body buildBody(Map<String, Object> emailRequest, List<Resource> attachments) throws JacksonException {
        return outputStream -> {
            try (JsonGenerator jsonGenerator = jsonFactory.createGenerator(ObjectWriteContext.empty(), outputStream, JsonEncoding.UTF8)) {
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

                String toEmail = (String) emailRequest.get("toEmail");
                if (toEmail != null && !toEmail.isBlank()) {
                    jsonGenerator.writeName("to");
                    jsonGenerator.writeStartArray();
                    jsonGenerator.writeStartObject();
                    jsonGenerator.writeStringProperty("email", toEmail);
                    jsonGenerator.writeEndObject();
                    jsonGenerator.writeEndArray();
                }

                @SuppressWarnings("unchecked")
                List<String> bccEmails = (List<String>) emailRequest.get("bccEmails");
                if (bccEmails != null && !bccEmails.isEmpty()) {
                    jsonGenerator.writeName("bcc");
                    jsonGenerator.writeStartArray();
                    for (String email : bccEmails) {
                        if (email != null && !email.isBlank()) {
                            jsonGenerator.writeStartObject();
                            jsonGenerator.writeStringProperty("email", email);
                            jsonGenerator.writeEndObject();
                        }
                    }
                    jsonGenerator.writeEndArray();
                }

                // Supports both existing "ccToEmail" (String) and new "ccEmails" (List<String>) without duplicate "cc" keys
                Set<String> ccRecipients = resolveCcRecipients(emailRequest);
                if (!ccRecipients.isEmpty()) {
                    jsonGenerator.writeName("cc");
                    jsonGenerator.writeStartArray();
                    for (String email : ccRecipients) {
                        jsonGenerator.writeStartObject();
                        jsonGenerator.writeStringProperty("email", email);
                        jsonGenerator.writeEndObject();
                    }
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

                // --- "attachments" (streams each file as chunked base64) ---
                if (!attachments.isEmpty()) {
                    jsonGenerator.writeName("attachments");
                    jsonGenerator.writeStartArray();
                    for (Resource attachment : attachments) {
                        String fileName = resolveAttachmentName(attachment);
                        try (InputStream fileInputStream = attachment.getInputStream()) {
                            jsonGenerator.writeStartObject();
                            jsonGenerator.writeStringProperty("name", fileName);
                            jsonGenerator.writeName("content");
                            jsonGenerator.writeBinary(fileInputStream, -1);
                            jsonGenerator.writeEndObject();
                        }
                    }
                    jsonGenerator.writeEndArray();
                }

                // --- "JSON END" ---
                jsonGenerator.writeEndObject();
                jsonGenerator.flush();
            }
        };
    }

    @SuppressWarnings("unchecked")
    private Set<String> resolveCcRecipients(Map<String, Object> emailRequest) {
        Set<String> ccSet = new LinkedHashSet<>();

        Object singleCc = emailRequest.get("ccToEmail");
        if (singleCc instanceof String cc && !cc.isBlank()) {
            ccSet.add(cc.trim());
        }

        Object multiCc = emailRequest.get("ccEmails");
        if (multiCc instanceof List<?> list) {
            for (Object item : list) {
                if (item instanceof String cc && !cc.isBlank()) {
                    ccSet.add(cc.trim());
                }
            }
        }

        return ccSet;
    }

    private String resolveAttachmentName(Resource attachment) {
        String name = attachment.getFilename();
        if (name != null && !name.isBlank()) {
            return name;
        }
        return "attachment_" + UUID.randomUUID() + ".zip";
    }
}