// Update commitCcInput to return { ok, list }
const commitCcInput = (rawText) => {
  const tokens = rawText
    .split(/[,;\s]+/)
    .map((s) => s.trim().toLowerCase())
    .filter(Boolean);

  if (!tokens.length) {
    setCcInput("");
    return { ok: true, list: ccList };
  }

  const primaryTo = toEmail.trim().toLowerCase();
  const added = [];
  let errorMsg = "";

  for (const email of tokens) {
    if (!isValidEmail(email)) {
      errorMsg = `Invalid CC email: "${email}"`;
      break;
    }
    if (email === primaryTo) {
      errorMsg = `"${email}" is already in the To field.`;
      continue;
    }
    if (ccList.includes(email) || added.includes(email)) {
      errorMsg = `"${email}" is already added in CC.`;
      continue;
    }
    if (ccList.length + added.length >= MAIL_LIMITS.MAX_CC_COUNT) {
      errorMsg = `Maximum ${MAIL_LIMITS.MAX_CC_COUNT} CC recipients allowed.`;
      break;
    }
    added.push(email);
  }

  const merged = added.length ? [...ccList, ...added] : ccList;
  if (added.length) {
    setCcList(merged);
  }

  if (errorMsg) {
    setErrors((prev) => ({ ...prev, cc: errorMsg }));
    return { ok: false, list: merged };
  }

  clearFieldError("cc");
  setCcInput("");
  return { ok: true, list: merged };
};

// Inside validateAll():
let resolvedCc = ccList;
if (ccInput.trim()) {
  const ccResult = commitCcInput(ccInput);
  if (!ccResult.ok) {
    nextErrors.cc = `Invalid CC email: "${ccInput.trim()}"`;
  } else {
    resolvedCc = ccResult.list;
  }
}
// Include resolvedCc in the returned object:
return {
  isValid: Object.keys(nextErrors).length === 0,
  cleanTo,
  cleanCc: resolvedCc.filter((c) => c !== cleanTo),
  cleanGreeting: cleanGreeting || "User",
  cleanSubject,
  cleanBody,
};

// Inside handleSend():
ccEmails: result.cleanCc.length ? result.cleanCc : null,




if (config.data instanceof FormData) {
  delete config.headers["Content-Type"]; // Let browser attach multipart/form-data + boundary
  return config; // Skip JSON encryption wrapper for multipart
}


import tools.jackson.databind.ObjectMapper;
import tools.jackson.core.JacksonException;


{
  "templateId": "FINCORE_CUSTOM_MAIL_V1",
  "toEmail": "recipient@sbi.co.in",
  "ccEmails": [
    "cc.user1@sbi.co.in",
    "cc.user2@sbi.co.in"
  ],
  "templateData": {
    "recipientName": "Ananya Sharma",
    "mailSubject": "Monthly GL Reconciliation Update",
    "mailBody": "Please complete the General Ledger verification before 5:00 PM today.\n\nThe reconciliation summary is attached for your review."
  }
}


{
  "toEmail": "recipient@sbi.co.in",
  "templateData": {
    "mailSubject": "FinCore System Notice",
    "mailBody": "Scheduled maintenance will occur tonight from 11:00 PM to 11:30 PM IST."
  }
}

{
  "templateId": "FINCORE_CUSTOM_MAIL_V1",
  "channel": "EMAIL",
  "language": "EN",
  "toEmail": "recipient@sbi.co.in",
  "ccEmails": ["cc.user1@sbi.co.in"],
  "subject": "Monthly GL Reconciliation Update",
  "templateData": {
    "recipientName": "Ananya Sharma",
    "mailBody": "Please complete the General Ledger verification before 5:00 PM today.\n\nNo further action is required once verified."
  }
}



