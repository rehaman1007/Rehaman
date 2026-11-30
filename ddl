package com.fincore.CommunicationService.config;

import java.util.Set;
import lombok.Data;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.stereotype.Component;

@Data
@Component
@ConfigurationProperties(prefix = "app.custom-mail")
public class CustomMailProperties {

    private String defaultTemplateId = "FINCORE_CUSTOM_MAIL_V1";
    private String defaultChannel = "EMAIL";
    private String defaultLanguage = "EN";

    private int greetingMaxLength = 80;
    private int subjectMinLength = 3;
    private int subjectMaxLength = 150;
    private int bodyMinLength = 10;
    private int bodyMaxLength = 5000;

    private int maxCcCount = 10;
    private int maxBccCount = 50;

    private int maxFiles = 3;
    private long maxFileSizeMb = 5;
    private long maxTotalSizeMb = 10;

    private Set<String> allowedExtensions = Set.of(
            "pdf", "xlsx", "xls", "csv", "doc", "docx", "txt", "png", "jpg", "jpeg"
    );

    public long getMaxFileSizeBytes() {
        return maxFileSizeMb * 1024L * 1024L;
    }

    public long getMaxTotalSizeBytes() {
        return maxTotalSizeMb * 1024L * 1024L;
    }
}


package com.fincore.CommunicationService.dto;

import java.util.List;
import java.util.Map;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * Dynamic request payload DTO for /send-custom-mail (supports both JSON and multipart requests).
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CustomMailPayload {

    /**
     * Template identifier. Defaults to app.custom-mail.default-template-id if omitted.
     */
    private String templateId;

    /**
     * Communication channel (e.g., EMAIL). Defaults to app.custom-mail.default-channel.
     */
    private String channel;

    /**
     * Template language code (e.g., EN, HI). Defaults to app.custom-mail.default-language.
     */
    private String language;

    /**
     * Primary recipient email address (required).
     */
    private String toEmail;

    /**
     * Optional CC email addresses.
     */
    private List<String> ccEmails;

    /**
     * Optional BCC email addresses (for future or backend-driven use).
     */
    private List<String> bccEmails;

    /**
     * Optional top-level subject override.
     * Resolution order: subject -> templateData.mailSubject -> DB template subject.
     */
    private String subject;

    /**
     * Dynamic template placeholders (e.g., recipientName, mailSubject, mailBody, or any custom keys).
     */
    private Map<String, Object> templateData;

    /**
     * Optional dynamic gateway attributes (e.g., replyTo, priority) forwarded if non-empty.
     */
    private Map<String, Object> extraParams;
}

package com.fincore.CommunicationService.util;

import com.fincore.CommunicationService.config.CustomMailProperties;
import com.fincore.CommunicationService.dto.CustomMailPayload;
import java.io.IOException;
import java.nio.file.Paths;
import java.util.*;
import java.util.regex.Pattern;
import lombok.RequiredArgsConstructor;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Component;
import org.springframework.web.multipart.MultipartFile;

@Component
@RequiredArgsConstructor
public class CustomMailValidator {

    private final CustomMailProperties props;

    private static final Pattern EMAIL_PATTERN =
            Pattern.compile("^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}$");

    private static final Pattern CONTROL_AND_JUNK =
            Pattern.compile("[\\u0000-\\u0008\\u000B\\u000C\\u000E-\\u001F\\u007F-\\u009F\\u200B-\\u200F\\u2028-\\u202F\\uFEFF\\uFFFD]");

    private static final Pattern GREETING_DISALLOWED =
            Pattern.compile("[^a-zA-Z0-9 .,'&()/-]");

    private static final Pattern SUBJECT_DISALLOWED =
            Pattern.compile("[^a-zA-Z0-9 .,;:!?'\"()\\[\\]{}&@#$%*+\\-/_₹]");

    private static final Pattern BODY_DISALLOWED =
            Pattern.compile("[^a-zA-Z0-9 \\t\\r\\n.,;:!?'\"()\\[\\]{}&@#$%*+\\-/_=|₹]");

    private static final Set<String> PROTECTED_GATEWAY_KEYS = Set.of(
            "url", "api_key", "senderId", "emailBody", "toEmail"
    );

    public ValidatedCustomMail validateAndSanitize(CustomMailPayload raw, List<MultipartFile> files) throws IOException {
        if (raw == null) {
            throw new IllegalArgumentException("Mail payload is required.");
        }

        // 1. Validate primary recipient
        String toEmail = normalizeEmail(raw.getToEmail());
        if (!EMAIL_PATTERN.matcher(toEmail).matches()) {
            throw new IllegalArgumentException("Invalid recipient email address.");
        }

        // 2. Validate & deduplicate CC / BCC lists
        List<String> cleanCc = validateRecipientList(raw.getCcEmails(), toEmail, props.getMaxCcCount(), "CC");
        List<String> cleanBcc = validateRecipientList(raw.getBccEmails(), toEmail, props.getMaxBccCount(), "BCC");

        // 3. Resolve dynamic defaults for templateId, channel, language
        String templateId = isBlank(raw.getTemplateId())
                ? props.getDefaultTemplateId()
                : raw.getTemplateId().trim();
        String channel = isBlank(raw.getChannel())
                ? props.getDefaultChannel()
                : raw.getChannel().trim().toUpperCase(Locale.ROOT);
        String language = isBlank(raw.getLanguage())
                ? props.getDefaultLanguage()
                : raw.getLanguage().trim().toUpperCase(Locale.ROOT);

        boolean isDefaultCustomTemplate = props.getDefaultTemplateId().equalsIgnoreCase(templateId);

        // 4. Dynamically sanitize all templateData entries
        Map<String, Object> cleanTemplateData = sanitizeTemplateData(raw.getTemplateData(), isDefaultCustomTemplate);

        // 5. Resolve & validate optional subject override (top-level subject takes precedence over templateData.mailSubject)
        String rawSubject = !isBlank(raw.getSubject())
                ? raw.getSubject()
                : Objects.toString(cleanTemplateData.get("mailSubject"), "");
        String cleanSubject = sanitizeSingleLine(rawSubject, SUBJECT_DISALLOWED, props.getSubjectMaxLength());

        if (isDefaultCustomTemplate && cleanSubject.length() < props.getSubjectMinLength()) {
            throw new IllegalArgumentException(
                    "Subject must be at least " + props.getSubjectMinLength() + " characters.");
        }
        if (!cleanSubject.isEmpty()) {
            cleanTemplateData.put("mailSubject", cleanSubject);
        }

        // 6. Sanitize optional extraParams (block overwriting sensitive gateway keys)
        Map<String, Object> cleanExtraParams = sanitizeExtraParams(raw.getExtraParams());

        // 7. Validate & convert attachments into retry-safe ByteArrayResources
        List<Resource> resources = validateAndConvertAttachments(files);

        CustomMailPayload sanitizedPayload = CustomMailPayload.builder()
                .templateId(templateId)
                .channel(channel)
                .language(language)
                .toEmail(toEmail)
                .ccEmails(cleanCc.isEmpty() ? null : cleanCc)
                .bccEmails(cleanBcc.isEmpty() ? null : cleanBcc)
                .subject(cleanSubject.isEmpty() ? null : cleanSubject)
                .templateData(cleanTemplateData)
                .extraParams(cleanExtraParams.isEmpty() ? null : cleanExtraParams)
                .build();

        return new ValidatedCustomMail(sanitizedPayload, resources);
    }

    private Map<String, Object> sanitizeTemplateData(Map<String, Object> rawData, boolean enforceDefaultCustomRules) {
        Map<String, Object> sanitized = new HashMap<>();

        if (rawData != null) {
            for (Map.Entry<String, Object> entry : rawData.entrySet()) {
                String key = entry.getKey();
                Object value = entry.getValue();
                if (isBlank(key) || value == null) continue;

                if (value instanceof String strVal) {
                    switch (key) {
                        case "recipientName" -> sanitized.put(key,
                                sanitizeSingleLine(strVal, GREETING_DISALLOWED, props.getGreetingMaxLength()));
                        case "mailSubject" -> sanitized.put(key,
                                sanitizeSingleLine(strVal, SUBJECT_DISALLOWED, props.getSubjectMaxLength()));
                        case "mailBody" -> sanitized.put(key, sanitizeBody(strVal));
                        default -> sanitized.put(key, sanitizeGenericString(strVal));
                    }
                } else {
                    // Preserve numbers, booleans, lists, or nested objects for dynamic FreeMarker templates
                    sanitized.put(key, value);
                }
            }
        }

        if (enforceDefaultCustomRules) {
            String greeting = Objects.toString(sanitized.get("recipientName"), "");
            sanitized.put("recipientName", greeting.isEmpty() ? "User" : greeting);

            String body = Objects.toString(sanitized.get("mailBody"), "");
            if (body.length() < props.getBodyMinLength()) {
                throw new IllegalArgumentException(
                        "Email body must be at least " + props.getBodyMinLength() + " characters.");
            }
        }

        return sanitized;
    }

    private Map<String, Object> sanitizeExtraParams(Map<String, Object> extraParams) {
        Map<String, Object> clean = new HashMap<>();
        if (extraParams == null) return clean;

        for (Map.Entry<String, Object> entry : extraParams.entrySet()) {
            String key = entry.getKey();
            Object val = entry.getValue();
            if (isBlank(key) || val == null || PROTECTED_GATEWAY_KEYS.contains(key)) continue;
            clean.put(key.trim(), val instanceof String s ? sanitizeGenericString(s) : val);
        }
        return clean;
    }

    private List<String> validateRecipientList(List<String> emails, String primaryTo, int maxCount, String label) {
        if (emails == null || emails.isEmpty()) return Collections.emptyList();

        Set<String> unique = new LinkedHashSet<>();
        for (String raw : emails) {
            if (isBlank(raw)) continue;
            String normalized = normalizeEmail(raw);
            if (!EMAIL_PATTERN.matcher(normalized).matches()) {
                throw new IllegalArgumentException("Invalid " + label + " email address: " + normalized);
            }
            if (!normalized.equals(primaryTo)) {
                unique.add(normalized);
            }
        }
        if (unique.size() > maxCount) {
            throw new IllegalArgumentException("Maximum " + maxCount + " " + label + " recipients allowed.");
        }
        return new ArrayList<>(unique);
    }

    private List<Resource> validateAndConvertAttachments(List<MultipartFile> files) throws IOException {
        if (files == null || files.isEmpty()) return Collections.emptyList();

        List<MultipartFile> nonNullFiles = files.stream().filter(Objects::nonNull).toList();
        if (nonNullFiles.size() > props.getMaxFiles()) {
            throw new IllegalArgumentException("Maximum " + props.getMaxFiles() + " attachments allowed.");
        }

        long totalBytes = 0L;
        List<Resource> resources = new ArrayList<>();

        for (MultipartFile file : nonNullFiles) {
            if (file.isEmpty() || file.getSize() == 0) {
                throw new IllegalArgumentException("Empty attachment is not allowed: " + file.getOriginalFilename());
            }
            if (file.getSize() > props.getMaxFileSizeBytes()) {
                throw new IllegalArgumentException(
                        "Attachment '" + file.getOriginalFilename() + "' exceeds the " + props.getMaxFileSizeMb() + " MB limit.");
            }
            totalBytes += file.getSize();
            if (totalBytes > props.getMaxTotalSizeBytes()) {
                throw new IllegalArgumentException(
                        "Combined attachments exceed the " + props.getMaxTotalSizeMb() + " MB total limit.");
            }

            String rawName = Objects.requireNonNullElse(file.getOriginalFilename(), "attachment");
            String safeFileName = Paths.get(rawName).getFileName().toString().replaceAll("[^a-zA-Z0-9._ -]", "_");

            String ext = safeFileName.contains(".")
                    ? safeFileName.substring(safeFileName.lastIndexOf('.') + 1).toLowerCase(Locale.ROOT)
                    : "";
            if (!props.getAllowedExtensions().contains(ext)) {
                throw new IllegalArgumentException("Unsupported attachment type: ." + ext);
            }

            byte[] bytes = file.getBytes();
            resources.add(new ByteArrayResource(bytes) {
                @Override
                public String getFilename() {
                    return safeFileName;
                }
            });
        }
        return resources;
    }

    private String sanitizeSingleLine(String input, Pattern disallowed, int maxLen) {
        if (input == null) return "";
        String cleaned = CONTROL_AND_JUNK.matcher(input).replaceAll("");
        cleaned = disallowed.matcher(cleaned).replaceAll("");
        cleaned = cleaned.replaceAll("[ \\t]{2,}", " ").trim();
        return cleaned.length() > maxLen ? cleaned.substring(0, maxLen).trim() : cleaned;
    }

    private String sanitizeBody(String input) {
        if (input == null) return "";
        String cleaned = CONTROL_AND_JUNK.matcher(input).replaceAll("")
                .replace("\r\n", "\n")
                .replace("\r", "\n");
        cleaned = BODY_DISALLOWED.matcher(cleaned).replaceAll("");

        String[] lines = cleaned.split("\n", -1);
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < lines.length; i++) {
            if (i > 0) sb.append('\n');
            sb.append(lines[i].replaceAll("[ \\t]{2,}", " ").trim());
        }

        String normalized = sb.toString().replaceAll("\\n{3,}", "\n\n").trim();
        return normalized.length() > props.getBodyMaxLength()
                ? normalized.substring(0, props.getBodyMaxLength()).trim()
                : normalized;
    }

    private String sanitizeGenericString(String input) {
        String cleaned = CONTROL_AND_JUNK.matcher(input).replaceAll("")
                .replaceAll("[ \\t]{2,}", " ")
                .trim();
        return cleaned.length() > props.getBodyMaxLength()
                ? cleaned.substring(0, props.getBodyMaxLength()).trim()
                : cleaned;
    }

    private String normalizeEmail(String email) {
        return email == null ? "" : email.trim().toLowerCase(Locale.ROOT);
    }

    private boolean isBlank(String s) {
        return s == null || s.trim().isEmpty();
    }

    public record ValidatedCustomMail(
            CustomMailPayload payload,
            List<Resource> attachments
    ) {}
}

package com.fincore.CommunicationService.service;

import java.util.List;
import java.util.Map;
import org.springframework.core.io.Resource;
import com.fincore.CommunicationService.dto.CustomMailPayload;
import com.fincore.CommunicationService.dto.EmailResponse;

public interface EmailService {

    /**
     * Standard dispatch without attachments.
     */
    EmailResponse sendEmail(String templateId, String toEmail, Map<String, Object> templateData);

    /**
     * Overloaded dispatch supporting file attachments
     */
    EmailResponse sendEmail(String templateId, String toEmail, Map<String, Object> templateData, Resource attachment);

    /**
     * High-velocity bulk dispatch using BCC arrays.
     * Optimizes 500 emails into a single Vendor API HTTP call.
     */
    EmailResponse sendBulkEmail(String templateId, List<String> bccEmails, Map<String, Object> templateData, Resource attachment);

    /**
     * Dynamic custom mail dispatch supporting configurable template, channel, language,
     * dynamic subject override, optional CC/BCC, extra gateway params, and multiple attachments.
     */
    EmailResponse sendCustomEmail(CustomMailPayload payload, List<Resource> attachments);
}




package com.fincore.CommunicationService.service;

import com.fincore.CommunicationService.cache.ExternalApiConfigProvider;
import com.fincore.CommunicationService.client.EmailGatewayClient;
import com.fincore.CommunicationService.config.CustomMailProperties;
import com.fincore.CommunicationService.dto.CustomMailPayload;
import com.fincore.CommunicationService.dto.EmailResponse;
import com.fincore.CommunicationService.exception.CommunicationExceptions.*;
import com.fincore.CommunicationService.model.FincoreSettings;
import io.github.resilience4j.circuitbreaker.annotation.CircuitBreaker;
import io.github.resilience4j.retry.annotation.Retry;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
@Slf4j
public class EmailServiceImpl implements EmailService {

    @Value("${app.preIpString:UAT}")
    private String environment;

    private final ExternalApiConfigProvider configProvider;
    private final TemplateEngineService templateService;
    private final EmailGatewayClient emailGatewayClient;
    private final CustomMailProperties customMailProperties;

    private static final String FUNCTIONALITY_EMAIL = "EMAIL";

    //===========================================================================================
    //                             Existing Email Dispatch Methods (Unchanged)
    //===========================================================================================

    @Override
    @Retry(name = "bankApiRetry", fallbackMethod = "handleTotalApiFailure")
    @CircuitBreaker(name = "bankApiCircuit", fallbackMethod = "handleTotalApiFailure")
    public EmailResponse sendEmail(String templateId, String toEmail, Map<String, Object> templateData) {
        return executeEmailDispatch(templateId, toEmail, null, templateData, null);
    }

    @Override
    @Retry(name = "bankApiRetry", fallbackMethod = "handleTotalApiFailure")
    @CircuitBreaker(name = "bankApiCircuit", fallbackMethod = "handleTotalApiFailure")
    public EmailResponse sendEmail(String templateId, String toEmail, Map<String, Object> templateData, Resource attachment) {
        return executeEmailDispatch(templateId, toEmail, null, templateData, attachment);
    }

    @Override
    @Retry(name = "bankApiRetry", fallbackMethod = "handleBulkApiFailure")
    @CircuitBreaker(name = "bankApiCircuit", fallbackMethod = "handleBulkApiFailure")
    public EmailResponse sendBulkEmail(String templateId, List<String> bccEmails, Map<String, Object> templateData, Resource attachment) {
        return executeEmailDispatch(templateId, null, bccEmails, templateData, attachment);
    }

    /**
     * Private core execution logic (unchanged for existing flows).
     */
    private EmailResponse executeEmailDispatch(String templateId, String toEmail, List<String> bccEmails,
                                               Map<String, Object> templateData, Resource attachment) {
        log.debug("Initiating Email Dispatch Pipeline for Template ID: {}", templateId);

        String emailBody = templateService.renderTemplate(templateId, "EMAIL", "EN", templateData);
        String subject = templateService.getTemplateSubject(templateId, "EMAIL", "EN");
        FincoreSettings config = configProvider.getConfig(FUNCTIONALITY_EMAIL, environment);

        Map<String, Object> emailRequestBody = new HashMap<>();
        emailRequestBody.put("url", config.getUrl());
        emailRequestBody.put("api_key", config.getApiKey());
        emailRequestBody.put("senderId", config.getSenderId());
        emailRequestBody.put("subject", subject);
        emailRequestBody.put("emailBody", emailBody);

        if (toEmail != null) emailRequestBody.put("toEmail", toEmail);
        if (bccEmails != null) emailRequestBody.put("bccEmails", bccEmails);

        int responseCode = emailGatewayClient.sendEmail(emailRequestBody, attachment);

        EmailResponse responseDto = new EmailResponse();
        responseDto.setStatus(responseCode);

        if (responseCode >= 200 && responseCode < 300) {
            responseDto.setMessage("Email Sent Successfully");
        } else {
            responseDto.setMessage("Email Sending Failed");
            throw new VendorDeliveryException("Email Provider rejected request. HTTP " + responseCode, null);
        }
        return responseDto;
    }

    //===========================================================================================
    //                             Dynamic Custom Mail Dispatch Methods
    //===========================================================================================

    @Override
    @Retry(name = "bankApiRetry", fallbackMethod = "handleCustomMailApiFailure")
    @CircuitBreaker(name = "bankApiCircuit", fallbackMethod = "handleCustomMailApiFailure")
    public EmailResponse sendCustomEmail(CustomMailPayload payload, List<Resource> attachments) {
        return executeCustomEmailDispatch(payload, attachments);
    }

    private EmailResponse executeCustomEmailDispatch(CustomMailPayload payload, List<Resource> attachments) {
        String templateId = resolveOrDefault(payload.getTemplateId(), customMailProperties.getDefaultTemplateId());
        String channel = resolveOrDefault(payload.getChannel(), customMailProperties.getDefaultChannel());
        String language = resolveOrDefault(payload.getLanguage(), customMailProperties.getDefaultLanguage());
        Map<String, Object> templateData = payload.getTemplateData() != null
                ? payload.getTemplateData()
                : Collections.emptyMap();

        log.debug("Initiating Dynamic Custom Mail Pipeline | templateId={} | channel={} | lang={} | to={}",
                templateId, channel, language, maskEmail(payload.getToEmail()));

        String emailBody = templateService.renderTemplate(templateId, channel, language, templateData);
        String subject = resolveDynamicSubject(payload, templateId, channel, language, templateData);

        FincoreSettings config = configProvider.getConfig(FUNCTIONALITY_EMAIL, environment);

        Map<String, Object> emailRequestBody = new HashMap<>();
        emailRequestBody.put("url", config.getUrl());
        emailRequestBody.put("api_key", config.getApiKey());
        emailRequestBody.put("senderId", config.getSenderId());
        emailRequestBody.put("subject", subject);
        emailRequestBody.put("emailBody", emailBody);

        if (payload.getToEmail() != null) {
            emailRequestBody.put("toEmail", payload.getToEmail());
        }
        if (payload.getCcEmails() != null && !payload.getCcEmails().isEmpty()) {
            emailRequestBody.put("ccEmails", payload.getCcEmails());
        }
        if (payload.getBccEmails() != null && !payload.getBccEmails().isEmpty()) {
            emailRequestBody.put("bccEmails", payload.getBccEmails());
        }
        if (payload.getExtraParams() != null && !payload.getExtraParams().isEmpty()) {
            payload.getExtraParams().forEach(emailRequestBody::putIfAbsent);
        }

        List<Resource> safeAttachments = attachments != null ? attachments : Collections.emptyList();
        int responseCode = emailGatewayClient.sendEmail(emailRequestBody, safeAttachments);

        EmailResponse responseDto = new EmailResponse();
        responseDto.setStatus(responseCode);

        if (responseCode >= 200 && responseCode < 300) {
            responseDto.setMessage("Email Sent Successfully");
        } else {
            responseDto.setMessage("Email Sending Failed");
            throw new VendorDeliveryException("Email Provider rejected request. HTTP " + responseCode, null);
        }
        return responseDto;
    }

    private String resolveDynamicSubject(CustomMailPayload payload, String templateId,
                                         String channel, String language, Map<String, Object> templateData) {
        if (payload.getSubject() != null && !payload.getSubject().isBlank()) {
            return payload.getSubject().trim();
        }
        if (templateData.get("mailSubject") != null) {
            String fromData = templateData.get("mailSubject").toString().trim();
            if (!fromData.isEmpty()) {
                return fromData;
            }
        }
        return templateService.getTemplateSubject(templateId, channel, language);
    }

    private String resolveOrDefault(String value, String fallback) {
        return (value != null && !value.isBlank()) ? value.trim() : fallback;
    }

    //===========================================================================================
    //                                  Fallback Hooks
    //===========================================================================================

    public EmailResponse handleTotalApiFailure(String templateId, String toEmail, Map<String, Object> templateData, Throwable ex) {
        return processFallback(toEmail, ex);
    }

    public EmailResponse handleTotalApiFailure(String templateId, String toEmail, Map<String, Object> templateData, Resource attachment, Throwable ex) {
        return processFallback(toEmail, ex);
    }

    public EmailResponse handleBulkApiFailure(String templateId, List<String> bccEmails, Map<String, Object> templateData, Resource attachment, Throwable ex) {
        return processFallback("BULK_ARRAY", ex);
    }

    public EmailResponse handleCustomMailApiFailure(CustomMailPayload payload, List<Resource> attachments, Throwable ex) {
        String identifier = payload != null ? maskEmail(payload.getToEmail()) : "UNKNOWN";
        return processFallback(identifier, ex);
    }

    private EmailResponse processFallback(String identifier, Throwable ex) {
        log.error("CRITICAL: Bank Email API unreachable for {}. Error: {}", identifier, ex.getMessage());
        if (ex instanceof TemplateNotFoundException || ex instanceof TemplateProcessingException) {
            throw (RuntimeException) ex;
        }
        throw new VendorDeliveryException("Total Bank API Infrastructure Failure", ex);
    }

    private String maskEmail(String email) {
        if (email == null || !email.contains("@"))
            return email;
        String[] p = email.split("@");
        return (p[0].length() <= 2 ? "**" : p[0].charAt(0) + "***" + p[0].charAt(p[0].length() - 1)) + "@" + p[1];
    }
}




package com.fincore.CommunicationService.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fincore.CommunicationService.config.CustomMailProperties;
import com.fincore.CommunicationService.dto.CustomMailPayload;
import com.fincore.CommunicationService.dto.EmailResponse;
import com.fincore.CommunicationService.service.EmailService;
import com.fincore.CommunicationService.util.CustomMailValidator;
import com.fincore.CommunicationService.util.CustomMailValidator.ValidatedCustomMail;
import java.io.IOException;
import java.util.Collections;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestPart;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

@RestController
@RequestMapping("/CC/communication")
@RequiredArgsConstructor
@Slf4j
public class CommunicationController {

    private final EmailService emailService;
    private final ObjectMapper objectMapper;
    private final CustomMailValidator customMailValidator;
    private final CustomMailProperties customMailProperties;

    //===========================================================================================
    //                                  Existing Endpoint (Unchanged)
    //===========================================================================================

    @PostMapping("/send-mail")
    public ResponseEntity<EmailResponse> sendMail(@RequestBody Map<String, Object> map) {
        String templateId = map.get("templateId").toString();
        String toEmail = map.get("toEmail").toString();
        @SuppressWarnings("unchecked")
        Map<String, Object> templateData = (Map<String, Object>) map.get("templateData");
        log.info("Sending Mail with Payload templateId={}, toEmail={}", templateId, toEmail);
        EmailResponse emailResponseDto = emailService.sendEmail(templateId, toEmail, templateData);
        return new ResponseEntity<>(emailResponseDto, HttpStatus.OK);
    }

    //===========================================================================================
    //                                  Dynamic Custom Mail Endpoints
    //===========================================================================================

    /**
     * Multipart entry point (used by React Mail Drawer with or without attachments).
     */
    @PostMapping(value = "/send-custom-mail", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<EmailResponse> sendCustomMailMultipart(
            @RequestPart("payload") String payloadJson,
            @RequestPart(value = "attachments", required = false) List<MultipartFile> attachments) throws IOException {

        CustomMailPayload rawPayload = objectMapper.readValue(payloadJson, CustomMailPayload.class);
        return processCustomMail(rawPayload, attachments);
    }

    /**
     * JSON-only entry point (for backend/API callers sending custom mail without attachments).
     */
    @PostMapping(value = "/send-custom-mail", consumes = MediaType.APPLICATION_JSON_VALUE)
    public ResponseEntity<EmailResponse> sendCustomMailJson(
            @RequestBody CustomMailPayload rawPayload) throws IOException {

        return processCustomMail(rawPayload, Collections.emptyList());
    }

    /**
     * Optional config endpoint so the React drawer can fetch live attachment/field limits dynamically.
     */
    @GetMapping("/custom-mail-config")
    public ResponseEntity<CustomMailProperties> getCustomMailConfig() {
        return ResponseEntity.ok(customMailProperties);
    }

    private ResponseEntity<EmailResponse> processCustomMail(
            CustomMailPayload rawPayload, List<MultipartFile> attachments) throws IOException {

        ValidatedCustomMail validated = customMailValidator.validateAndSanitize(rawPayload, attachments);
        CustomMailPayload cleanPayload = validated.payload();

        log.info("Sending Custom Mail | templateId={} | channel={} | lang={} | to={} | ccCount={} | bccCount={} | attachments={}",
                cleanPayload.getTemplateId(),
                cleanPayload.getChannel(),
                cleanPayload.getLanguage(),
                maskEmail(cleanPayload.getToEmail()),
                cleanPayload.getCcEmails() != null ? cleanPayload.getCcEmails().size() : 0,
                cleanPayload.getBccEmails() != null ? cleanPayload.getBccEmails().size() : 0,
                validated.attachments().size());

        EmailResponse response = emailService.sendCustomEmail(cleanPayload, validated.attachments());
        return new ResponseEntity<>(response, HttpStatus.OK);
    }

    private String maskEmail(String email) {
        if (email == null || !email.contains("@")) {
            return email;
        }
        String[] p = email.split("@");
        return (p[0].length() <= 2 ? "**" : p[0].charAt(0) + "***" + p[0].charAt(p[0].length() - 1)) + "@" + p[1];
    }
}


