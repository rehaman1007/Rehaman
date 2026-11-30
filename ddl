package com.fincore.CommunicationService.service;

import java.util.List;
import java.util.Map;
import org.springframework.core.io.Resource;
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
     * Custom mail dispatch supporting dynamic subject, optional CC recipients,
     * and multiple validated attachments.
     */
    EmailResponse sendCustomEmail(String templateId, String toEmail, List<String> ccEmails,
                                  Map<String, Object> templateData, List<Resource> attachments);
}

package com.fincore.CommunicationService.service;

import com.fincore.CommunicationService.exception.CommunicationExceptions.*;
import io.github.resilience4j.circuitbreaker.annotation.CircuitBreaker;
import io.github.resilience4j.retry.annotation.Retry;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import com.fincore.CommunicationService.cache.ExternalApiConfigProvider;
import com.fincore.CommunicationService.client.EmailGatewayClient;
import com.fincore.CommunicationService.dto.EmailResponse;
import com.fincore.CommunicationService.model.FincoreSettings;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.springframework.core.io.Resource;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

/**
 * <p><b> Business Logic Layer for Email Dispatch.</b></p>
 * <p>Handles the functionality for sending emails through a primary provider,
 * incorporating a circuit breaker pattern to ensure system resilience.</p>
 *
 * <p>This class is designed to support a fallback mechanism for future upgrades.
 * Currently, failed messages are routed to a Dead Letter Queue (DLQ) as the fallback strategy.</p>
 *
 * <p>In the event of any errors during processing, a {@link VendorDeliveryException} is thrown.
 * This exception is intended to be caught and handled by the OTP consumer.</p>
 *
 * @author SHUBHANKAR (v1018405)
 * @contributor [Add contributor names/IDs here]
 * @version 1.0
 * @since 2026-06-22
 * @see VendorDeliveryException
 */
@Service
@RequiredArgsConstructor
@Slf4j
public class EmailServiceImpl implements EmailService {

    @Value("${app.preIpString:UAT}")
    private String environment;

    private final ExternalApiConfigProvider configProvider;
    private final TemplateEngineService templateService;
    private final EmailGatewayClient emailGatewayClient;

    private static final String FUNCTIONALITY_EMAIL = "EMAIL";

    //===========================================================================================
    //                             Existing Email Dispatch Methods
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
    //                             Custom Mail Dispatch Methods (New)
    //===========================================================================================

    @Override
    @Retry(name = "bankApiRetry", fallbackMethod = "handleCustomMailApiFailure")
    @CircuitBreaker(name = "bankApiCircuit", fallbackMethod = "handleCustomMailApiFailure")
    public EmailResponse sendCustomEmail(String templateId, String toEmail, List<String> ccEmails,
                                         Map<String, Object> templateData, List<Resource> attachments) {
        return executeCustomEmailDispatch(templateId, toEmail, ccEmails, templateData, attachments);
    }

    /**
     * Dedicated execution pipeline for custom emails with dynamic subject,
     * optional CC list, and multiple attachments.
     */
    private EmailResponse executeCustomEmailDispatch(String templateId, String toEmail, List<String> ccEmails,
                                                     Map<String, Object> templateData, List<Resource> attachments) {
        log.debug("Initiating Custom Email Dispatch Pipeline for Template ID: {} | To: {}", templateId, maskEmail(toEmail));

        String emailBody = templateService.renderTemplate(templateId, "EMAIL", "EN", templateData);
        String subject = templateService.getTemplateSubject(templateId, "EMAIL", "EN");

        if (templateData != null && templateData.get("mailSubject") != null) {
            String customSubject = templateData.get("mailSubject").toString().trim();
            if (!customSubject.isEmpty()) {
                subject = customSubject;
            }
        }

        FincoreSettings config = configProvider.getConfig(FUNCTIONALITY_EMAIL, environment);

        Map<String, Object> emailRequestBody = new HashMap<>();
        emailRequestBody.put("url", config.getUrl());
        emailRequestBody.put("api_key", config.getApiKey());
        emailRequestBody.put("senderId", config.getSenderId());
        emailRequestBody.put("subject", subject);
        emailRequestBody.put("emailBody", emailBody);

        if (toEmail != null) emailRequestBody.put("toEmail", toEmail);
        if (ccEmails != null && !ccEmails.isEmpty()) emailRequestBody.put("ccEmails", ccEmails);

        int responseCode = emailGatewayClient.sendEmail(emailRequestBody, attachments);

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

    public EmailResponse handleCustomMailApiFailure(String templateId, String toEmail, List<String> ccEmails,
                                                    Map<String, Object> templateData, List<Resource> attachments, Throwable ex) {
        return processFallback(maskEmail(toEmail), ex);
    }

    private EmailResponse processFallback(String identifier, Throwable ex) {
        log.error("CRITICAL: Bank Email API unreachable for {}. Error: {}", identifier, ex.getMessage());
        if (ex instanceof TemplateNotFoundException || ex instanceof TemplateProcessingException) {
            throw (RuntimeException) ex;
        }
        throw new VendorDeliveryException("Total Bank API Infrastructure Failure", ex);
    }

    /**
     * Mask the email to satisfy PII Data masking.
     * @param email Recipients email
     * @return Masked email
     */
    private String maskEmail(String email) {
        if (email == null || !email.contains("@"))
            return email;
        String[] p = email.split("@");
        return (p[0].length() <= 2 ? "**" : p[0].charAt(0) + "***" + p[0].charAt(p[0].length() - 1)) + "@" + p[1];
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
 * Request payload DTO for the multipart /send-custom-mail endpoint.
 * Deserialized from the "payload" form-data JSON part.
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CustomMailPayload {

    /**
     * Optional template identifier. Defaults to FINCORE_CUSTOM_MAIL_V1 if omitted.
     */
    private String templateId;

    /**
     * Primary recipient email address (required).
     */
    private String toEmail;

    /**
     * Optional CC email addresses.
     */
    private List<String> ccEmails;

    /**
     * Dynamic template fields: recipientName, mailSubject, mailBody.
     */
    private Map<String, Object> templateData;
}




package com.fincore.CommunicationService.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fincore.CommunicationService.dto.CustomMailPayload;
import com.fincore.CommunicationService.dto.EmailResponse;
import com.fincore.CommunicationService.service.EmailService;
import com.fincore.CommunicationService.util.CustomMailValidator;
import com.fincore.CommunicationService.util.CustomMailValidator.ValidatedMailData;
import java.io.IOException;
import java.util.List;
import java.util.Map;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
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
    //                                  New Custom Mail Endpoint
    //===========================================================================================

    @PostMapping(value = "/send-custom-mail", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ResponseEntity<EmailResponse> sendCustomMail(
            @RequestPart("payload") String payloadJson,
            @RequestPart(value = "attachments", required = false) List<MultipartFile> attachments) throws IOException {

        CustomMailPayload rawPayload = objectMapper.readValue(payloadJson, CustomMailPayload.class);
        ValidatedMailData validated = customMailValidator.validateAndSanitize(rawPayload, attachments);

        log.info("Sending Custom Mail | templateId={} | to={} | ccCount={} | attachmentCount={}",
                validated.templateId(),
                maskEmail(validated.toEmail()),
                validated.ccEmails() != null ? validated.ccEmails().size() : 0,
                validated.attachments().size());

        EmailResponse emailResponseDto = emailService.sendCustomEmail(
                validated.templateId(),
                validated.toEmail(),
                validated.ccEmails(),
                validated.templateData(),
                validated.attachments()
        );

        return new ResponseEntity<>(emailResponseDto, HttpStatus.OK);
    }

    private String maskEmail(String email) {
        if (email == null || !email.contains("@")) {
            return email;
        }
        String[] p = email.split("@");
        return (p[0].length() <= 2 ? "**" : p[0].charAt(0) + "***" + p[0].charAt(p[0].length() - 1)) + "@" + p[1];
    }
}

