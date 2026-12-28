User is able to perform the Copy paste the Password into the password field	==>>  Obs_26090048_01
When user enters the password less then tha minimum characters the signin button is getting disabled but no Tooltip message is displayed for the user. Example: Please enter minimum 6 character value	==>>  Obs_26090048_03
When user enters the invalid password and click on view icon the password gets unmasked then remove the incorrect password and enter the valid password then the valid password is getting displayed to the user	==>>  Obs_26090048_04
When user places the mouse over on username or password fields message is displayed as Please fill out this field, instead the message should be displayed as Enter Username when placed on Unsername and viceversa for password	==>>  Obs_26090048_05



import React, { useEffect, useRef, useState, useCallback } from "react";
import axios from "axios";
import api from "../../config/axiosConfig";
import { useDispatch, useSelector } from "react-redux";
import { useNavigate } from "react-router-dom";
import { Box, InputAdornment, IconButton } from "@mui/material";
import PersonIcon from "@mui/icons-material/Person";
import LockIcon from "@mui/icons-material/Lock";
import Visibility from "@mui/icons-material/Visibility";
import VisibilityOff from "@mui/icons-material/VisibilityOff";
import JSEncrypt from "jsencrypt";
import { jwtDecrypt } from "jose"; // <-- Added jose import for JWE
import LogoImg from "../../assets/Logos/Fincore_transperent.svg";
import LoginErrorDialog from "./components/LoginErrorDialog";
import LoginWithOTP from "./components/LoginWithOTP";
import fTitle from "../../assets/Logos/Fincore_title.png";
import UpdatePassword from "./components/UpdatePassword";
import {
  Root,
  ContainerInner,
  Content,
  LeftCol,
  RightCol,
  LogoWrap,
  BrandSub,
  BigHeading,
  SubText,
  FeatureList,
  FeatureItem,
  Bullet,
  GlassCard,
  FormTitle,
  StyledTextField,
  PrimaryButton,
  SubHeadingText,
} from "./components/LoginStyles";
import { resolveConfig } from "../../config/EnvironmentConfig";
import Copyright from "../../components/copyright/Copyright";
import { loginSuccess } from "../../store/slices/authSlice";
import { setMenus, setSelectedMenuItem } from "../../store/slices/menuSlice";
import { setTabId } from "../../store/slices/tabSlice";

export default function Login() {
  const [content, setContent] = useState(null);
  const { publicKey } = useSelector((state) => state.appConfig);

  const dispatch = useDispatch();
  const navigate = useNavigate();
  const menus = useSelector((state) => state.menus.menus);

  const [userId, setUserId] = useState("");
  const [password, setPassword] = useState("");
  const [showPassword, setShowPassword] = useState(false);

  const [error, setError] = useState("");
  const [passwordError, setPasswordError] = useState("");

  const [page, setPage] = useState("HOME"); // HOME | UPDATE | OTP
  const [showDialog, setShowDialog] = useState(false);
  const [dialogConfig, setDialogConfig] = useState({
    heading: "",
    content: "",
    type: "", // invalid | error | locked | restricted | rateLimit | denied | warning
  });
  const [loading, setLoading] = useState(false);
  const [userIdDisabled, setUserIdDisabled] = useState(false);
  const [otpData, setOtpData] = useState(null);

  const userIdInputRef = useRef(null);
  const passwordInputRef = useRef(null);

  // Load static content JSON
  useEffect(() => {
    const loadContent = async () => {
      try {
        const res = await axios.get("/loginContent.json");
        setContent(res.data);
      } catch (err) {
        console.error("Failed to load content JSON:", err);
      }
    };
    loadContent();
  }, []);

  // Focus User ID initially
  useEffect(() => {
    let timer;
    if (page === "HOME" && userIdInputRef.current && !loading) {
      timer = setTimeout(() => {
        userIdInputRef.current.focus();
      }, 100);
    }
    return () => clearTimeout(timer);
  }, [page, loading]);

  // Post-authentication navigation handler
  useEffect(() => {
    if (menus?.length > 0 && menus[0]?.route) {
      const targetRoute = menus[0].hasChildren
        ? `/choose-option${menus[0].route}`
        : menus[0].route;
      navigate(targetRoute, { replace: true });
    }
  }, [menus, navigate]);

  const handleDialogClose = useCallback(() => {
    setShowDialog(false);
    // setDialogConfig({ heading: null, content: null, type: null });
  }, []);

  const openLoginErrorDialog = useCallback((heading, content, type) => {
    setShowDialog(true);
    setDialogConfig({ heading, content, type });
  }, []);

  const validateId = (id) => {
    if (!id) return false;
    const regex = /^(?:\d{7}|v\d{7}|tcs\d{7}|tcsv\d{7})$/;
    return regex.test(id.trim().toLowerCase());
  };

  const handleUserIdChange = (raw) => {
    if (userIdDisabled) return;
    const val = (raw || "").replace(/\s+/g, "");
    const m = val.match(/^([A-Za-z]*)(.*)$/);
    let prefixCandidate = (m?.[1] || "").toLowerCase();
    const rest = m?.[2] || "";

    const allowedPrefixList = ["", "t", "tc", "tcs", "tcsv", "v"];
    if (!allowedPrefixList.some((p) => prefixCandidate.startsWith(p))) {
      prefixCandidate = "";
    }

    let digitsPart = rest.replace(/\D/g, "");
    if (digitsPart.length > 7) digitsPart = digitsPart.slice(0, 7);

    const newVal = prefixCandidate + digitsPart;
    if (digitsPart.length <= 7) {
      setUserId(newVal);
    }
    if (error) setError("");
  };

  const handleUserIdPaste = (e) => {
    e.preventDefault();
    const paste = (e.clipboardData || window.clipboardData).getData("text");
    handleUserIdChange(paste);
  };

  // Unified Login & Validation Execution
  const handleLogin = async (e) => {
    if (e) e.preventDefault();
    if (loading) return; // Prevent double-clicks

    setError("");
    setPasswordError("");

    if (!validateId(userId)) {
      setError("Invalid User ID");
      userIdInputRef.current?.focus();
      return;
    }

    if (!password || password.trim().length < 8) {
      setPasswordError("Password must be at least 8 characters.");
      passwordInputRef.current?.focus();
      return;
    }

    if (!publicKey) {
      openLoginErrorDialog(
        "Initialization Error",
        "Encryption key failed to fetch. Please refresh the page and try again.",
        "warning",
      );
      return;
    }

    try {
      setLoading(true);
      const payloadUserId = userId.trim();

      // Encrypt the password using the fetched key
      const encryptor = new JSEncrypt();
      encryptor.setPublicKey(publicKey);
      const encryptedPassword = encryptor.encrypt(password);

      if (!encryptedPassword) throw new Error("Encryption failed.");

      const res = await api.post(`${resolveConfig("/LS")}/auth/login`, {
        userId: payloadUserId,
        password: encryptedPassword,
      });

      const result = res?.data?.data || {};

      // Support fetching AES key mapped from Axios headers (Axios lowercases header keys)
      if (!result.payloadEncryptionKey) {
        result.payloadEncryptionKey = res.headers["x-payload-key"];
      }

      if (res.status === 202 && res?.data?.success) {
        setOtpData(result);
        setPage("OTP");
      } else if (res.status === 200 && res?.data?.success) {
        await handleDirectSessionEstablish(result); // <-- Added await for JWE decryption
      } else {
        openLoginErrorDialog(
          "Login Failed",
          result.message ||
            res?.data?.message ||
            "Something went wrong, please try again.",
          "error",
        );
      }
    } catch (err) {
      console.error("Login error:", err);

      // Handle Network / CORS Errors
      if (!err.response) {
        openLoginErrorDialog(
          "Network Error",
          "Unable to reach the server. Please check your internet connection.",
          "error",
        );
        return;
      }

      // Handle specific HTTP Status codes
      const status = err.response.status;
      const errResult = err.response.data?.data || {};

      const message =
        err.response.data?.message || "Something went wrong, please try again.";

      if (status === 400) {
        openLoginErrorDialog("Too Many OTP Requests", message, "rateLimit");
        return;
      }

      if (status === 401) {
        openLoginErrorDialog("Invalid Credentials", message, "invalid");
        return;
      }

      if (status === 428) {
        setPage("UPDATE");
        setUserIdDisabled(true);
        return;
      }

      // Handle API-specific business logic errors
      if (errResult?.userStatus === "RESTRICTED") {
        openLoginErrorDialog(
          "Access Restricted",
          "This system is restricted to use FinCore. Please contact the administrator.",
          "restricted",
        );
        return;
      }

      if (errResult?.passwordLoginStatus === "INACTIVE") {
        openLoginErrorDialog(
          "Account Locked",
          "This account is locked and cannot sign in to FinCore. Please contact the administrator.",
          "locked",
        );
        return;
      }

      // Default fallback error
      const handledStatuses = [400, 401, 428];

      if (
        !handledStatuses.includes(status) &&
        errResult?.userStatus !== "RESTRICTED" &&
        errResult?.passwordLoginStatus !== "INACTIVE"
      ) {
        openLoginErrorDialog("Login Failed", message, "error");
      }
    } finally {
      setLoading(false);
    }
  };

  const handleKeyDown = (e) => {
    if (e.key === "Enter" && !loading) {
      e.preventDefault();
      handleLogin();
    }
  };

  const handlePasswordUpdateSuccess = () => {
    setPage("HOME");
    setUserIdDisabled(false);
    setPassword("");
  };

  const enableEditingBackToHome = () => {
    setPage("HOME");
    setUserIdDisabled(false);
    setError("");
    setPasswordError("");
    setPassword("");
    setOtpData(null);
  };

  // Shared token payload & redux session hydration (Updated for JWE parsing)
  const handleDirectSessionEstablish = async (result) => {
    if (!result?.roleData?.root_menus?.length) {
      openLoginErrorDialog(
        "Access Denied",
        "You don't have enough permissions to access this application.",
        "denied",
      );
      return;
    }

    const encryptedToken = result.accessToken;
    const base64AesKey = result.payloadEncryptionKey;

    if (!base64AesKey) {
      console.error("Missing Decryption Key in Headers!");
      openLoginErrorDialog("Login Error", "Missing Decryption Key.", "error");
      return;
    }

    let user;
    try {
      // Convert the Base64 AES Key into a Cryptographic Buffer
      const secretKey = Uint8Array.from(atob(base64AesKey), (c) =>
        c.charCodeAt(0),
      );

      // Decrypt the token in the browser's memory using jose
      const { payload } = await jwtDecrypt(encryptedToken, secretKey);
      user = payload;
    } catch (error) {
      console.error("Failed to decrypt the JWE token!", error);
      openLoginErrorDialog(
        "Login Error",
        "Failed to securely read user profile.",
        "error",
      );
      return;
    }

    const tabId = crypto.randomUUID();

    dispatch(
      loginSuccess({
        token: encryptedToken, // Storing raw encrypted token
        user,
        payloadEncryptionKey: base64AesKey,
      }),
    );

    dispatch(setTabId(tabId));
    dispatch(setMenus(result.roleData.root_menus));
    dispatch(setSelectedMenuItem(result.roleData.root_menus[0]));

    const bc = new BroadcastChannel("auth");
    setTimeout(() => {
      bc.postMessage({ type: "USER_LOGGED_IN", tabId, userId: user.userId });
      bc.close(); // Memory cleanup
    }, 1000);
  };

  if (!content) return null;

  return (
    <Root sx={{ justifyContent: "space-between", padding: 0 }}>
      {/* ... Existing Layout Containers ... */}
      <Box
        sx={{
          flexGrow: 1,
          display: "flex",
          alignItems: "center",
          width: "100%",
          py: { xs: 4, md: 6 },
          px: { xs: 2.5, sm: 4, md: 6 },
        }}
      >
        <ContainerInner>
          <Content
            sx={{
              display: "flex",
              flexDirection: { xs: "column", md: "row" },
              gap: { xs: 5, md: 4 },
            }}
          >
            <LeftCol>
              <LogoWrap>
                <Box
                  component="img"
                  src={LogoImg}
                  alt="Logo Icon"
                  sx={{ width: { xs: 100, sm: 130, md: 150 }, height: "auto" }}
                />
                <Box sx={{ textAlign: { xs: "center", md: "left" } }}>
                  <Box
                    component="img"
                    src={fTitle}
                    alt="FinCore"
                    sx={{
                      height: { xs: 28, md: 35 },
                      width: "auto",
                      mx: { xs: "auto", md: 0 },
                      mt: { xs: 2, md: 5 },
                      mb: 1,
                    }}
                  />
                  <BrandSub>{content?.brand?.subtitle}</BrandSub>
                </Box>
              </LogoWrap>

              <Box
                sx={{
                  display: { xs: "none", md: "block" },
                  mt: 2,
                  mb: 1,
                  textAlign: { xs: "center", md: "left" },
                }}
              >
                <BigHeading>
                  {(content?.hero?.welcomeTitle || "").split(" - ")[0]}
                </BigHeading>
                {content?.hero?.welcomeTitle?.includes(" - ") && (
                  <SubHeadingText>
                    {content?.hero?.welcomeTitle.split(" - ")[1]}
                  </SubHeadingText>
                )}
              </Box>

              <SubText
                sx={{
                  display: { xs: "none", md: "block" },
                  textAlign: { xs: "center", md: "left" },
                }}
              >
                {content?.hero?.subText}
              </SubText>

              <Box sx={{ display: { xs: "none", md: "block" }, mt: 3 }}>
                <BigHeading>{content?.legal?.title}</BigHeading>
                <FeatureList sx={{ mt: 2 }}>
                  {content?.legal?.items.map((item, idx) => (
                    <FeatureItem key={idx}>
                      <Bullet /> {item}
                    </FeatureItem>
                  ))}
                </FeatureList>
              </Box>
            </LeftCol>

            <RightCol
              sx={{
                display: "flex",
                flexDirection: "column",
                alignItems: "center",
                width: "100%",
              }}
            >
              <GlassCard elevation={3} sx={{ width: "100%" }}>
                <FormTitle align="center">
                  {page === "OTP"
                    ? "Two-Factor Verification"
                    : content?.form?.signIn}
                </FormTitle>

                {page === "HOME" && (
                  <form onSubmit={handleLogin}>
                    <StyledTextField
                      fullWidth
                      required
                      inputRef={userIdInputRef}
                      label="User ID"
                      placeholder={content?.form?.userIdPlaceholder}
                      margin="dense"
                      value={userId}
                      onChange={(e) => handleUserIdChange(e.target.value)}
                      onPaste={handleUserIdPaste}
                      onKeyDown={handleKeyDown}
                      error={Boolean(error)}
                      helperText={error || " "}
                      disabled={userIdDisabled || loading}
                      autoComplete="username"
                      InputProps={{
                        startAdornment: (
                          <InputAdornment position="start">
                            <PersonIcon />
                          </InputAdornment>
                        ),
                      }}
                    />

                    <StyledTextField
                      fullWidth
                      required
                      inputRef={passwordInputRef}
                      label="Password"
                      placeholder="Enter your Password"
                      type={showPassword ? "text" : "password"}
                      margin="dense"
                      value={password}
                      onChange={(e) => {
                        setPassword(e.target.value);
                        if (passwordError) setPasswordError("");
                      }}
                      onKeyDown={handleKeyDown}
                      error={Boolean(passwordError)}
                      helperText={passwordError || " "}
                      disabled={loading}
                      autoComplete="current-password"
                      InputProps={{
                        startAdornment: (
                          <InputAdornment position="start">
                            <LockIcon />
                          </InputAdornment>
                        ),
                        endAdornment: password.trim() && (
                          <InputAdornment position="end">
                            <IconButton
                              onClick={() => setShowPassword(!showPassword)}
                              edge="end"
                              disabled={loading}
                              type="button"
                              aria-label={
                                showPassword ? "Hide password" : "Show password"
                              }
                            >
                              {showPassword ? (
                                <Visibility />
                              ) : (
                                <VisibilityOff />
                              )}
                            </IconButton>
                          </InputAdornment>
                        ),
                      }}
                    />

                    <PrimaryButton
                      type="submit"
                      variant="contained"
                      disabled={
                        loading || !userId || password.trim().length < 8
                      }
                    >
                      {loading
                        ? content?.form?.checking || "Verifying..."
                        : content?.form?.signInButton}
                    </PrimaryButton>
                  </form>
                )}

                {page === "OTP" && (
                  <LoginWithOTP
                    userId={userId}
                    otpData={otpData}
                    openLoginErrorDialog={openLoginErrorDialog}
                    onBackToHome={enableEditingBackToHome}
                    onSessionEstablished={handleDirectSessionEstablish}
                  />
                )}

                {page === "UPDATE" && (
                  <UpdatePassword
                    userId={userId}
                    publicKey={publicKey}
                    openLoginErrorDialog={openLoginErrorDialog}
                    onUpdateSuccess={handlePasswordUpdateSuccess}
                  />
                )}
              </GlassCard>

              {/* Mobile Legal Box */}
              <Box
                sx={{
                  display: { xs: "block", md: "none" },
                  mt: 5,
                  width: "100%",
                }}
              >
                <BigHeading
                  sx={{
                    fontSize: { xs: "1.2rem", md: "1.5rem" },
                    textAlign: "center",
                    mb: 2,
                  }}
                >
                  {content?.legal?.title}
                </BigHeading>
                <FeatureList>
                  {content?.legal?.items.map((item, idx) => (
                    <FeatureItem
                      key={idx}
                      sx={{ fontSize: { xs: "0.875rem", sm: "1rem" } }}
                    >
                      <Bullet /> <span style={{ flex: 1 }}>{item}</span>
                    </FeatureItem>
                  ))}
                </FeatureList>
              </Box>
            </RightCol>
          </Content>
        </ContainerInner>
      </Box>

      <Box sx={{ width: "100%", zIndex: 2 }}>
        <Copyright />
      </Box>

      {/* Passed type dynamically here */}
      <LoginErrorDialog
        showErrorDialog={showDialog}
        title={dialogConfig.heading}
        content={dialogConfig.content}
        type={dialogConfig.type}
        onDialogClose={handleDialogClose}
      />
    </Root>
  );
}


import React, { useState, useEffect } from "react";
import LockIcon from "@mui/icons-material/Lock";
import VisibilityOff from "@mui/icons-material/VisibilityOff";
import Visibility from "@mui/icons-material/Visibility";
import { Box, Typography, IconButton, InputAdornment } from "@mui/material";
import CheckCircleIcon from "@mui/icons-material/CheckCircle";
import CancelIcon from "@mui/icons-material/Cancel";
import RadioButtonCheckedIcon from "@mui/icons-material/RadioButtonChecked";
import axios from "axios";
import {
  StyledTextField,
  PrimaryButton,
  FormTitle,
  RequirementRow,
  RequirementText,
} from "./LoginStyles";
import { resolveConfig } from "../../../config/EnvironmentConfig";
import JSEncrypt from "jsencrypt";

const UpdatePassword = ({
  userId,
  publicKey,
  openLoginErrorDialog,
  onUpdateSuccess,
}) => {
  const [showPassword, setShowPassword] = useState(false);
  const [password, setPassword] = useState("");
  const [content, setContent] = useState(null);
  const [changingInput, setChangingInput] = useState(false);
  const [requirementsMet, setRequirementsMet] = useState({
    length: false,
    uppercase: false,
    lowercase: false,
    number: false,
    specialChar: false,
    // notPrevious: false,
  });

  useEffect(() => {
    const loadContent = async () => {
      try {
        const res = await axios.get("/loginContent.json");
        setContent(res.data);
      } catch (err) {
        console.error("Failed to load content JSON:", err);
      }
    };
    loadContent();
  }, []);
  const validatePassword = (password) => {
    if (password !== "") {
      const length = password.length >= 8 && password.length <= 16;
      const uppercase = /[A-Z]/.test(password);
      const lowercase = /[a-z]/.test(password);
      const number = /[0-9]/.test(password);
      const specialChar = /[^A-Za-z0-9]/.test(password);
      // const notPrevious = !prev.includes(hashedPass);
      setRequirementsMet({
        length,
        uppercase,
        lowercase,
        number,
        specialChar,
        //notPrevious,
      });
    }
  };
  const RequirementItem = ({ valid, typing, children }) => (
    <Box>
      <RequirementRow>
        <IconButton size="small" disableRipple>
          {typing ? (
            valid ? (
              <CheckCircleIcon color={"success"} />
            ) : (
              <CancelIcon color={"error"} />
            )
          ) : (
            <RadioButtonCheckedIcon color="linear-gradient(to right,#0f172a,#1e3a8a,#1e293b)" />
          )}
        </IconButton>
        <RequirementText>
          <Typography>{children}</Typography>
        </RequirementText>
      </RequirementRow>
    </Box>
  );
  const passwordValid = Object.values(requirementsMet).every(Boolean);
  const handlePassword = (e) => {
    let password = e.target.value;
    setPassword(e.target.value);
    if (password !== "") {
      setChangingInput(true);
      validatePassword(password);
    } else {
      setChangingInput(false);
    }
  };
  const updatePassword = async () => {
    // 1. Fetching the Public Key from the backend
    if (!publicKey) {
      throw new Error("Could not retrieve encryption key.");
    }

    // 2. Encrypting the password
    const encryptor = new JSEncrypt();
    encryptor.setPublicKey(publicKey);
    const encryptedPassword = encryptor.encrypt(password);

    if (!encryptedPassword) {
      throw new Error("Encryption failed.");
    }

    const payload = {
      userId,
      password: encryptedPassword,
    };
    try {
      const response = await axios.post(
        `${resolveConfig("/LS") ?? ""}/auth/update-password`,
        payload,
      );

      if (response?.data?.data) {
        if (response.data?.data?.updateFlag === true) {
          openLoginErrorDialog(
            "Updated Successfully",
            "Your password has been updated.Please try logging in now.",
          );
          setTimeout(() => {
            onUpdateSuccess();
          }, 1500);
        }
      } else {
        console.error("Failed to update password");
        openLoginErrorDialog(
          "Update Failed",
          "Failed to update your password. Please try again later",
        );
      }
    } catch (e) {
      openLoginErrorDialog(
        "Update Failed",
        "Failed to update your password. Please try again later",
      );
    }
  };
  const toggleShowPassword = () => setShowPassword((s) => !s);

  return (
    <>
      <FormTitle>{content?.form?.updatePassword?.title}</FormTitle>
      <StyledTextField
        fullWidth
        label="User ID"
        placeholder={content?.form?.userIdPlaceholder}
        margin="dense"
        value={userId}
        disabled={true}
        autoComplete="username"
        InputProps={{
          startAdornment: (
            <InputAdornment position="start">
              <PersonIcon />
            </InputAdornment>
          ),
        }}
      />

      <StyledTextField
        fullWidth
        label={content?.form?.updatePassword?.newPasswordLable}
        type={showPassword ? "text" : "password"}
        placeholder={content?.form?.updatePassword?.newPasswordPlaceholder}
        value={password}
        onChange={handlePassword}
        variant="outlined"
        margin="normal"
        InputProps={{
          startAdornment: (
            <InputAdornment position="start">
              <LockIcon />
            </InputAdornment>
          ),
          endAdornment: (
            <InputAdornment position="end">
              <IconButton
                aria-label={showPassword ? "Hide password" : "Show password"}
                onClick={toggleShowPassword}
                edge="end"
              >
                {showPassword ? <Visibility /> : <VisibilityOff />}
              </IconButton>
            </InputAdornment>
          ),
        }}
      />
      <PrimaryButton
        fullWidth
        variant="contained"
        onClick={() => {
          updatePassword();
        }}
        disabled={!passwordValid}
      >
        {content?.form?.updatePassword?.updateButton}
      </PrimaryButton>

      <Box>
        <Box mt={2}>
          {(content?.form?.updatePassword?.requirements || []).map((r) => (
            <RequirementItem
              key={r?.key}
              valid={requirementsMet[r?.key]}
              typing={changingInput}
            >
              {r.text}
            </RequirementItem>
          ))}
        </Box>
      </Box>
    </>
  );
};

export default UpdatePassword;
