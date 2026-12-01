import { useState, useRef, useEffect, useMemo } from "react";
import {
  Drawer,
  Button,
  Stack,
  Typography,
  IconButton,
  CircularProgress,
  Box,
  Tooltip,
  Chip,
  Fade,
  Collapse,
  InputBase,
  alpha,
} from "@mui/material";
import CloseIcon from "@mui/icons-material/Close";
import ContentCopyIcon from "@mui/icons-material/ContentCopy";
import CheckIcon from "@mui/icons-material/Check";
import DeleteOutlineIcon from "@mui/icons-material/DeleteOutline";
import LockOutlinedIcon from "@mui/icons-material/LockOutlined";
import LockOpenOutlinedIcon from "@mui/icons-material/LockOpenOutlined";
import SwapVertIcon from "@mui/icons-material/SwapVert";
import TerminalIcon from "@mui/icons-material/Terminal";
import ContentPasteIcon from "@mui/icons-material/ContentPaste";
import KeyboardReturnIcon from "@mui/icons-material/KeyboardReturn";
import useCustomSnackbar from "../../../utils/useCustomSnackbar";
import { encryptPayload, decryptPayload } from "../../../utils/cryptoUtil";
import { useSelector } from "react-redux";

/**
 * Normalizes strings, JSON strings, or JS objects into formatted display text
 * and detects the payload type for terminal rendering.
 */
function formatCryptoOutput(rawResult, currentMode) {
  if (rawResult === null || rawResult === undefined) {
    return { text: "", format: "TEXT" };
  }

  // Already an object/array returned directly by crypto utility
  if (typeof rawResult === "object") {
    return {
      text: JSON.stringify(rawResult, null, 2),
      format: "JSON",
    };
  }

  const rawString = String(rawResult);

  if (currentMode === "encrypt") {
    return { text: rawString, format: "CIPHER" };
  }

  // Decrypt mode: unwrap { text } wrapper or pretty-print JSON payloads
  try {
    const parsed = JSON.parse(rawString);

    if (typeof parsed === "object" && parsed !== null) {
      const keys = Object.keys(parsed);
      // Unwrap internal { text: "..." } wrapper used for plain-text encryption
      if (keys.length === 1 && keys[0] === "text" && parsed.text !== undefined) {
        const inner = parsed.text;
        if (typeof inner === "object" && inner !== null) {
          return { text: JSON.stringify(inner, null, 2), format: "JSON" };
        }
        if (typeof inner === "string") {
          try {
            const innerParsed = JSON.parse(inner);
            if (typeof innerParsed === "object" && innerParsed !== null) {
              return {
                text: JSON.stringify(innerParsed, null, 2),
                format: "JSON",
              };
            }
          } catch {
            // Plain text inside wrapper
          }
          return { text: inner, format: "TEXT" };
        }
        return { text: String(inner), format: "TEXT" };
      }

      // Standard JSON object / array payload
      return {
        text: JSON.stringify(parsed, null, 2),
        format: "JSON",
      };
    }

    return { text: String(parsed), format: "TEXT" };
  } catch {
    return { text: rawString, format: "TEXT" };
  }
}

/**
 * Lightweight, XSS-safe JSON syntax highlighter for the terminal view.
 */
function renderHighlightedJson(jsonString) {
  const tokenRegex =
    /("(?:\\u[a-fA-F0-9]{4}|\\[^u]|[^\\"])*"(\s*:)?|\b(true|false|null)\b|-?\d+(?:\.\d*)?(?:[eE][+-]?\d+)?)/g;

  const nodes = [];
  let lastIndex = 0;
  let match;
  let keyIndex = 0;

  while ((match = tokenRegex.exec(jsonString)) !== null) {
    if (match.index > lastIndex) {
      nodes.push(
        <span key={`p-${keyIndex++}`} style={{ color: "#8b949e" }}>
          {jsonString.slice(lastIndex, match.index)}
        </span>,
      );
    }

    const token = match[0];
    let color = "#79c0ff"; // number

    if (token.startsWith('"')) {
      color = match[2] ? "#7ee787" : "#a5d6ff"; // key vs string value
    } else if (token === "true" || token === "false") {
      color = "#ff7b72"; // boolean
    } else if (token === "null") {
      color = "#d2a8ff"; // null
    }

    nodes.push(
      <span key={`t-${keyIndex++}`} style={{ color }}>
        {token}
      </span>,
    );

    lastIndex = tokenRegex.lastIndex;
  }

  if (lastIndex < jsonString.length) {
    nodes.push(
      <span key={`p-${keyIndex++}`} style={{ color: "#8b949e" }}>
        {jsonString.slice(lastIndex)}
      </span>,
    );
  }

  return nodes;
}

const customScrollbarSx = {
  "&::-webkit-scrollbar": { width: 6, height: 6 },
  "&::-webkit-scrollbar-track": { background: "transparent" },
  "&::-webkit-scrollbar-thumb": {
    backgroundColor: "rgba(148, 163, 184, 0.35)",
    borderRadius: 999,
  },
  "&::-webkit-scrollbar-thumb:hover": {
    backgroundColor: "rgba(148, 163, 184, 0.55)",
  },
};

export default function CryptoDrawer({ isOpen, setIsOpen }) {
  const showSnackbar = useCustomSnackbar();
  const [mode, setMode] = useState("encrypt");
  const [input, setInput] = useState("");
  const [output, setOutput] = useState("");
  const [outputFormat, setOutputFormat] = useState("TEXT");
  const [executionMeta, setExecutionMeta] = useState(null);
  const [loading, setLoading] = useState(false);
  const [copied, setCopied] = useState(false);

  const inputRef = useRef(null);
  const copyTimerRef = useRef(null);

  const sessionKey = useSelector(
    (state) => state?.auth?.payloadEncryptionKey || null,
  );

  useEffect(() => {
    return () => {
      if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
    };
  }, []);

  const handleClose = () => setIsOpen(false);

  const triggerCopiedIndicator = () => {
    setCopied(true);
    if (copyTimerRef.current) clearTimeout(copyTimerRef.current);
    copyTimerRef.current = setTimeout(() => setCopied(false), 2000);
  };

  const copyToClipboard = async (text, silent = false) => {
    try {
      await navigator.clipboard.writeText(text);
      triggerCopiedIndicator();
      if (!silent) {
        showSnackbar("Copied to clipboard.", "success");
      }
      return true;
    } catch {
      if (!silent) {
        showSnackbar("Failed to copy to clipboard.", "error");
      }
      return false;
    }
  };

  const handleModeChange = (nextMode) => {
    if (nextMode === mode) return;
    setMode(nextMode);
    setOutput("");
    setExecutionMeta(null);
    setCopied(false);
    setTimeout(() => inputRef.current?.focus(), 60);
  };

  const handleReset = () => {
    setInput("");
    setOutput("");
    setExecutionMeta(null);
    setCopied(false);
    inputRef.current?.focus();
  };

  const handlePasteFromClipboard = async () => {
    try {
      const clipText = await navigator.clipboard.readText();
      if (clipText) {
        setInput(clipText);
        inputRef.current?.focus();
      }
    } catch {
      showSnackbar("Clipboard read permission denied.", "warning");
    }
  };

  const handleSwapOutputToInput = () => {
    if (!output) return;
    const nextMode = mode === "encrypt" ? "decrypt" : "encrypt";
    setInput(output);
    setMode(nextMode);
    setOutput("");
    setExecutionMeta(null);
    setCopied(false);
    setTimeout(() => inputRef.current?.focus(), 60);
  };

  const handleProcess = async () => {
    if (loading) return;

    if (!sessionKey) {
      showSnackbar(
        "Unable to fetch session key. Please log in again.",
        "warning",
      );
      return;
    }

    const trimmed = input.trim();
    if (!trimmed) {
      showSnackbar("Please enter or paste text to process.", "warning");
      return;
    }

    setLoading(true);
    const startTime = performance.now();

    try {
      let rawResult;

      if (mode === "encrypt") {
        // If user entered a valid JSON object/array, encrypt it natively;
        // otherwise wrap plain text so decrypt can cleanly recover it.
        let payloadToEncrypt = { text: input };
        try {
          const parsedInput = JSON.parse(trimmed);
          if (typeof parsedInput === "object" && parsedInput !== null) {
            payloadToEncrypt = parsedInput;
          }
        } catch {
          // Plain string input — keep { text: input }
        }
        rawResult = await encryptPayload(payloadToEncrypt, sessionKey);
      } else {
        rawResult = await decryptPayload(trimmed, sessionKey);
      }

      const { text: formattedOutput, format } = formatCryptoOutput(
        rawResult,
        mode,
      );
      const elapsedMs = Math.max(1, Math.round(performance.now() - startTime));

      setOutput(formattedOutput);
      setOutputFormat(format);
      setExecutionMeta({
        mode,
        elapsedMs,
        size: formattedOutput.length,
        timestamp: new Date().toLocaleTimeString([], {
          hour: "2-digit",
          minute: "2-digit",
          second: "2-digit",
        }),
      });

      const autoCopied = await copyToClipboard(formattedOutput, true);
      showSnackbar(
        autoCopied
          ? `${mode === "encrypt" ? "Encrypted" : "Decrypted"} & copied to clipboard.`
          : `${mode === "encrypt" ? "Encryption" : "Decryption"} successful.`,
        "success",
      );
    } catch (error) {
      setOutput("");
      setExecutionMeta(null);
      showSnackbar(error.message || "Unable to process the input.", "error");
    } finally {
      setLoading(false);
    }
  };

  const handleKeyDown = (e) => {
    if (e.key === "Enter" && !e.shiftKey) {
      e.preventDefault();
      handleProcess();
    }
  };

  const renderedOutput = useMemo(() => {
    if (!output) return null;
    if (outputFormat === "JSON") {
      return renderHighlightedJson(output);
    }
    return output;
  }, [output, outputFormat]);

  const isEncrypt = mode === "encrypt";

  return (
    <Drawer
      anchor="right"
      open={isOpen}
      onClose={handleClose}
      transitionDuration={{ enter: 240, exit: 180 }}
      PaperProps={{
        sx: {
          width: { xs: "100vw", sm: 460, md: 500 },
          height: "100dvh",
          maxHeight: "100dvh",
          overflow: "hidden",
          display: "flex",
          flexDirection: "column",
          border: "none",
          bgcolor: "background.paper",
        },
      }}
    >
      {/* Header */}
      <Box
        sx={{
          px: 2.25,
          py: 1.5,
          display: "flex",
          alignItems: "center",
          justifyContent: "space-between",
          borderBottom: 1,
          borderColor: "divider",
          flexShrink: 0,
        }}
      >
        <Stack direction="row" spacing={1.25} alignItems="center">
          <Box
            sx={{
              width: 34,
              height: 34,
              borderRadius: 1.75,
              display: "grid",
              placeItems: "center",
              bgcolor: (theme) => alpha(theme.palette.primary.main, 0.12),
              color: "primary.main",
              transition: "transform 0.2s ease",
            }}
          >
            <TerminalIcon fontSize="small" />
          </Box>
          <Box>
            <Typography variant="subtitle1" fontWeight={700} lineHeight={1.2}>
              Payload Crypto
            </Typography>
            <Stack direction="row" spacing={0.75} alignItems="center">
              <Box
                sx={{
                  width: 7,
                  height: 7,
                  borderRadius: "50%",
                  bgcolor: sessionKey ? "success.main" : "warning.main",
                }}
              />
              <Typography variant="caption" color="text.secondary">
                {sessionKey ? "Session key active" : "Session key missing"}
              </Typography>
            </Stack>
          </Box>
        </Stack>

        <IconButton onClick={handleClose} size="small" aria-label="Close drawer">
          <CloseIcon fontSize="small" />
        </IconButton>
      </Box>

      {/* Main Body — locked to remaining viewport height */}
      <Box
        sx={{
          flex: 1,
          minHeight: 0,
          display: "flex",
          flexDirection: "column",
          gap: 1.75,
          p: { xs: 1.75, sm: 2.25 },
          overflow: "hidden",
        }}
      >
        {/* Animated Segmented Mode Switcher */}
        <Box
          role="tablist"
          aria-label="Crypto operation mode"
          sx={{
            position: "relative",
            display: "grid",
            gridTemplateColumns: "1fr 1fr",
            p: 0.5,
            borderRadius: 2,
            bgcolor: (theme) =>
              theme.palette.mode === "dark"
                ? alpha(theme.palette.common.white, 0.06)
                : alpha(theme.palette.common.black, 0.05),
            border: 1,
            borderColor: "divider",
            flexShrink: 0,
          }}
        >
          {/* Sliding active pill */}
          <Box
            sx={{
              position: "absolute",
              top: 4,
              bottom: 4,
              left: 4,
              width: "calc(50% - 4px)",
              borderRadius: 1.5,
              bgcolor: "background.paper",
              boxShadow: (theme) =>
                theme.palette.mode === "dark"
                  ? "0 2px 8px rgba(0,0,0,0.45)"
                  : "0 2px 8px rgba(15,23,42,0.1)",
              transform: isEncrypt ? "translateX(0%)" : "translateX(100%)",
              transition: "transform 0.22s cubic-bezier(0.4, 0, 0.2, 1)",
              pointerEvents: "none",
            }}
          />

          {[
            {
              value: "encrypt",
              label: "Encrypt",
              icon: <LockOutlinedIcon sx={{ fontSize: 17 }} />,
            },
            {
              value: "decrypt",
              label: "Decrypt",
              icon: <LockOpenOutlinedIcon sx={{ fontSize: 17 }} />,
            },
          ].map((item) => {
            const active = mode === item.value;
            return (
              <Box
                key={item.value}
                component="button"
                type="button"
                role="tab"
                aria-selected={active}
                onClick={() => handleModeChange(item.value)}
                sx={{
                  position: "relative",
                  zIndex: 1,
                  display: "flex",
                  alignItems: "center",
                  justifyContent: "center",
                  gap: 0.75,
                  py: 0.85,
                  border: "none",
                  background: "transparent",
                  cursor: "pointer",
                  borderRadius: 1.5,
                  fontFamily: "inherit",
                  fontSize: "0.875rem",
                  fontWeight: active ? 600 : 500,
                  color: active ? "primary.main" : "text.secondary",
                  transition: "color 0.2s ease",
                  "&:hover": {
                    color: active ? "primary.main" : "text.primary",
                  },
                }}
              >
                {item.icon}
                {item.label}
              </Box>
            );
          })}
        </Box>

        {/* Scrollable Input Box (bounded height) */}
        <Box
          sx={{
            flexShrink: 0,
            display: "flex",
            flexDirection: "column",
            borderRadius: 2,
            border: 1,
            borderColor: "divider",
            bgcolor: (theme) =>
              theme.palette.mode === "dark"
                ? alpha(theme.palette.common.white, 0.02)
                : alpha(theme.palette.common.black, 0.015),
            transition: "border-color 0.2s ease, box-shadow 0.2s ease",
            "&:focus-within": {
              borderColor: "primary.main",
              boxShadow: (theme) =>
                `0 0 0 3px ${alpha(theme.palette.primary.main, 0.14)}`,
            },
          }}
        >
          {/* Input toolbar */}
          <Stack
            direction="row"
            alignItems="center"
            justifyContent="space-between"
            sx={{
              px: 1.5,
              py: 0.75,
              borderBottom: 1,
              borderColor: "divider",
            }}
          >
            <Typography
              variant="caption"
              fontWeight={600}
              color="text.secondary"
              sx={{ letterSpacing: 0.3, textTransform: "uppercase" }}
            >
              {isEncrypt ? "Plain Text / JSON Input" : "Encrypted Payload"}
            </Typography>
            <Stack direction="row" spacing={0.5} alignItems="center">
              {input && (
                <Typography
                  variant="caption"
                  color="text.disabled"
                  sx={{ mr: 0.5, fontFamily: "monospace" }}
                >
                  {input.length} chars
                </Typography>
              )}
              <Tooltip title="Paste from clipboard">
                <IconButton
                  size="small"
                  onClick={handlePasteFromClipboard}
                  sx={{ p: 0.5 }}
                >
                  <ContentPasteIcon sx={{ fontSize: 15 }} />
                </IconButton>
              </Tooltip>
              {input && (
                <Tooltip title="Clear">
                  <IconButton
                    size="small"
                    onClick={handleReset}
                    sx={{ p: 0.5 }}
                  >
                    <DeleteOutlineIcon sx={{ fontSize: 16 }} />
                  </IconButton>
                </Tooltip>
              )}
            </Stack>
          </Stack>

          {/* Bounded scrollable textarea */}
          <Box
            sx={{
              minHeight: { xs: 96, sm: 110 },
              maxHeight: { xs: "22dvh", sm: "25dvh" },
              overflowY: "auto",
              px: 1.5,
              py: 1,
              ...customScrollbarSx,
            }}
          >
            <InputBase
              inputRef={inputRef}
              multiline
              fullWidth
              minRows={3}
              value={input}
              onChange={(e) => setInput(e.target.value)}
              onKeyDown={handleKeyDown}
              placeholder={
                isEncrypt
                  ? 'Enter plain text or paste JSON...\ne.g. { "userId": "1042", "active": true }'
                  : "Paste IV:Ciphertext payload and press Enter..."
              }
              sx={{
                fontFamily:
                  '"JetBrains Mono", "Fira Code", Consolas, Menlo, monospace',
                fontSize: "0.82rem",
                lineHeight: 1.55,
                alignItems: "flex-start",
              }}
            />
          </Box>

          {/* Keyboard shortcut hint */}
          <Stack
            direction="row"
            alignItems="center"
            justifyContent="space-between"
            sx={{
              px: 1.5,
              py: 0.6,
              borderTop: 1,
              borderColor: "divider",
              bgcolor: (theme) => alpha(theme.palette.action.hover, 0.35),
              borderBottomLeftRadius: 8,
              borderBottomRightRadius: 8,
            }}
          >
            <Typography
              variant="caption"
              color="text.secondary"
              sx={{ fontSize: "0.7rem" }}
            >
              Press <strong>Enter</strong> to {mode} ·{" "}
              <strong>Shift + Enter</strong> for newline
            </Typography>
          </Stack>
        </Box>

        {/* Action Button */}
        <Button
          variant="contained"
          onClick={handleProcess}
          disabled={loading || !input.trim()}
          startIcon={
            loading ? (
              <CircularProgress size={16} color="inherit" />
            ) : isEncrypt ? (
              <LockOutlinedIcon fontSize="small" />
            ) : (
              <LockOpenOutlinedIcon fontSize="small" />
            )
          }
          endIcon={
            !loading ? (
              <KeyboardReturnIcon sx={{ fontSize: "16px !important", opacity: 0.75 }} />
            ) : null
          }
          fullWidth
          sx={{
            flexShrink: 0,
            py: 1.05,
            borderRadius: 2,
            textTransform: "none",
            fontWeight: 600,
            boxShadow: "none",
            transition: "all 0.2s ease",
            "&:hover": { boxShadow: "none" },
          }}
        >
          {loading
            ? isEncrypt
              ? "Encrypting..."
              : "Decrypting..."
            : isEncrypt
              ? "Encrypt Payload"
              : "Decrypt Payload"}
        </Button>

        {/* Terminal Output Area — takes all remaining viewport height & scrolls internally */}
        <Box
          sx={{
            flex: 1,
            minHeight: 0,
            display: "flex",
            flexDirection: "column",
            borderRadius: 2,
            overflow: "hidden",
            bgcolor: "#0d1117",
            border: "1px solid #262c36",
            color: "#e6edf3",
            transition: "border-color 0.25s ease",
            ...(output && {
              borderColor: "#30363d",
            }),
          }}
        >
          {/* Terminal Top Bar */}
          <Stack
            direction="row"
            alignItems="center"
            justifyContent="space-between"
            sx={{
              px: 1.5,
              py: 0.9,
              bgcolor: "#161b22",
              borderBottom: "1px solid #262c36",
              flexShrink: 0,
            }}
          >
            <Stack direction="row" spacing={1} alignItems="center">
              {/* macOS-style terminal dots */}
              <Stack direction="row" spacing={0.6}>
                <Box sx={{ width: 9, height: 9, borderRadius: "50%", bgcolor: "#ff5f56" }} />
                <Box sx={{ width: 9, height: 9, borderRadius: "50%", bgcolor: "#ffbd2e" }} />
                <Box sx={{ width: 9, height: 9, borderRadius: "50%", bgcolor: "#27c93f" }} />
              </Stack>

              <Typography
                variant="caption"
                sx={{
                  color: "#8b949e",
                  fontFamily: "monospace",
                  fontSize: "0.74rem",
                  ml: 0.5,
                }}
              >
                output
              </Typography>

              <Fade in={Boolean(output)} unmountOnExit>
                <Chip
                  label={outputFormat}
                  size="small"
                  sx={{
                    height: 18,
                    fontSize: "0.65rem",
                    fontWeight: 700,
                    fontFamily: "monospace",
                    bgcolor:
                      outputFormat === "JSON"
                        ? "rgba(126, 231, 135, 0.14)"
                        : outputFormat === "CIPHER"
                          ? "rgba(121, 192, 255, 0.14)"
                          : "rgba(210, 168, 255, 0.14)",
                    color:
                      outputFormat === "JSON"
                        ? "#7ee787"
                        : outputFormat === "CIPHER"
                          ? "#79c0ff"
                          : "#d2a8ff",
                    "& .MuiChip-label": { px: 0.8 },
                  }}
                />
              </Fade>
            </Stack>

            {/* Terminal action controls */}
            <Fade in={Boolean(output)}>
              <Stack direction="row" spacing={0.5} alignItems="center">
                <Tooltip
                  title={
                    isEncrypt
                      ? "Send to Decrypt input"
                      : "Send to Encrypt input"
                  }
                >
                  <IconButton
                    size="small"
                    onClick={handleSwapOutputToInput}
                    sx={{
                      color: "#8b949e",
                      p: 0.5,
                      "&:hover": { color: "#e6edf3", bgcolor: "rgba(255,255,255,0.08)" },
                    }}
                  >
                    <SwapVertIcon sx={{ fontSize: 16 }} />
                  </IconButton>
                </Tooltip>

                <Tooltip title={copied ? "Copied" : "Copy output"}>
                  <IconButton
                    size="small"
                    onClick={() => copyToClipboard(output, false)}
                    sx={{
                      color: copied ? "#3fb950" : "#8b949e",
                      p: 0.5,
                      transition: "color 0.2s ease",
                      "&:hover": {
                        color: copied ? "#3fb950" : "#e6edf3",
                        bgcolor: "rgba(255,255,255,0.08)",
                      },
                    }}
                  >
                    {copied ? (
                      <CheckIcon sx={{ fontSize: 16 }} />
                    ) : (
                      <ContentCopyIcon sx={{ fontSize: 15 }} />
                    )}
                  </IconButton>
                </Tooltip>
              </Stack>
            </Fade>
          </Stack>

          {/* Terminal Scrollable Viewport */}
          <Box
            sx={{
              flex: 1,
              minHeight: 0,
              overflowY: "auto",
              overflowX: "auto",
              p: 1.75,
              ...customScrollbarSx,
            }}
          >
            {output ? (
              <Fade in={Boolean(output)} timeout={220}>
                <Box
                  component="pre"
                  sx={{
                    m: 0,
                    fontFamily:
                      '"JetBrains Mono", "Fira Code", Consolas, Menlo, monospace',
                    fontSize: "0.8rem",
                    lineHeight: 1.6,
                    color: "#e6edf3",
                    whiteSpace:
                      outputFormat === "CIPHER" ? "pre-wrap" : "pre-wrap",
                    wordBreak:
                      outputFormat === "CIPHER" ? "break-all" : "break-word",
                  }}
                >
                  {renderedOutput}
                </Box>
              </Fade>
            ) : (
              <Stack
                height="100%"
                alignItems="center"
                justifyContent="center"
                spacing={0.75}
                sx={{ color: "#6e7681", textAlign: "center", px: 2 }}
              >
                <Typography
                  variant="body2"
                  sx={{ fontFamily: "monospace", fontSize: "0.8rem" }}
                >
                  $ waiting for payload...
                </Typography>
                <Typography
                  variant="caption"
                  sx={{ color: "#484f58", fontSize: "0.72rem" }}
                >
                  Output formats automatically and copies to clipboard.
                </Typography>
              </Stack>
            )}
          </Box>

          {/* Terminal Status Footer */}
          <Collapse in={Boolean(executionMeta)}>
            {executionMeta && (
              <Stack
                direction="row"
                alignItems="center"
                justifyContent="space-between"
                sx={{
                  px: 1.5,
                  py: 0.65,
                  bgcolor: "#161b22",
                  borderTop: "1px solid #262c36",
                  fontFamily: "monospace",
                  fontSize: "0.7rem",
                  color: "#8b949e",
                  flexShrink: 0,
                }}
              >
                <Stack direction="row" spacing={1.25} alignItems="center">
                  <Box component="span" sx={{ color: "#3fb950" }}>
                    ● {executionMeta.mode === "encrypt" ? "ENCRYPTED" : "DECRYPTED"}
                  </Box>
                  <Box component="span">{executionMeta.elapsedMs}ms</Box>
                  <Box component="span">{executionMeta.size} chars</Box>
                </Stack>
                <Box component="span" sx={{ color: copied ? "#3fb950" : "#8b949e" }}>
                  {copied ? "✓ Auto-copied" : executionMeta.timestamp}
                </Box>
              </Stack>
            )}
          </Collapse>
        </Box>
      </Box>
    </Drawer>
  );
}