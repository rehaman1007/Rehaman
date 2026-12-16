Privacy Violation: Heap Inspection (2 issues)
Abstract
Storing sensitive data in a String object makes it impossible to reliably purge the data from memory.
Explanation
Sensitive data (such as passwords, social security numbers, credit card numbers, and so on) stored in memory can be
leaked if memory is not cleared after use. Often, Strings are used to store sensitive data, however, becauseString
objects are immutable, only the JVM garbage collector can remove the value of a String from memory can only be
done by the JVM garbage collector. The garbage collector is not required to run unless the JVM is low on memory, so
there is no guarantee as to when garbage collection will take place. In the event of an application crash, a memory
dump of the application might reveal sensitive data. Example 1: The following code converts a password from a
character array to a String.
private JPasswordField pf;
...
final char[] password = pf.getPassword();
...
String passwordAsString = new String(password);
This category was derived from the Cigital Java Rulepack.
Recommendation
Always clear sensitive data that is no longer needed. Instead of storing sensitive data in immutable objects such as
Strings, use byte arrays or character arrays that you can clear programmatically. Example 2: The following code
clears memory after a password is used.
private JPasswordField pf;
...
final char[] password = pf.getPassword();
// use the password
...
// erase when finished
Arrays.fill(password, ' ');
Engine Breakdown
SCA WebInspect SecurityScope Total
Privacy Violation: Heap Inspection 2 0 0 2
Total 2 0 0 2
Privacy Violation: Heap Inspection High
Package: com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 662 (Privacy
Violation: Heap Inspection) High
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Source Details
Source: Read resolvedPasswordLoginStatus
From: com.fincore.gateway.Service.LoginServiceImpl.recordMfaLoginSuccessAndGetProfi
le
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:629
626 UserDto userDto = new UserDto();
627 userDto.setUserId(user.getUserId());
628 userDto.setLastLoginAt(now);
629 userDto.setUserStatus(resolvedPasswordLoginStatus);
630 userDto.setPasswordLoginStatus(resolvedPasswordLoginStatus);
631 userDto.setValidCredentials(true);
632 userDto.setUser(initializeTokenData(user, userRole));
Sink Details
Sink: java.lang.String.String()
Enclosing Method: maskUserIdForLog()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:662
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
659 masked[i] = '*';
660 }
661 }
662 return new String(masked);
663 }
664
665 }
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 662 (Privacy
Violation: Heap Inspection) High
Issue Details
Kingdom: Security Features
Scan Engine: SCA (Data Flow)
Privacy Violation: Heap Inspection High
Package: com.fincore.gateway.Controller
src/main/java/com/fincore/gateway/Controller/AuthController.java, line 662 (Privacy
Violation: Heap Inspection) High
Source Details
Source: Read resolvedPasswordLoginStatus
From: com.fincore.gateway.Service.LoginServiceImpl.recordMfaLoginSuccessAndGetProfi
le
File: src/main/java/com/fincore/gateway/Service/LoginServiceImpl.java:630
627 userDto.setUserId(user.getUserId());
628 userDto.setLastLoginAt(now);
629 userDto.setUserStatus(resolvedPasswordLoginStatus);
630 userDto.setPasswordLoginStatus(resolvedPasswordLoginStatus);
631 userDto.setValidCredentials(true);
632 userDto.setUser(initializeTokenData(user, userRole));
633 return userDto;
Sink Details
Sink: java.lang.String.String()
Enclosing Method: maskUserIdForLog()
File: src/main/java/com/fincore/gateway/Controller/AuthController.java:662
Taint Flags: PRIMARY_KEY, PRIVATE, VALIDATED_PORTABILITY_FLAW_FILE_SEPARATOR
659 masked[i] = '*';
660 }
661 }
662 return new String(masked);
663 }
664
665 }
