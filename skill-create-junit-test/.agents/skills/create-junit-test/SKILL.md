---
name: create-junit-test
description: 'Create or refactor Java unit tests following JUnit 5, AssertJ, and Mockito conventions. Use when the user asks to "write tests for X", "create junit tests", "refactor tests in Y", or "test this class". Also use for test maintenance when the code under test has evolved — e.g. "constructor signature changed", "update tests after refactoring", "tests broke after I changed the class", "fix tests to match new API". Takes an optional class name or file path.'
argument-hint: '[ClassName or path]'
---

# Create JUnit Test

Generate or refactor Java unit tests with JUnit 5, AssertJ and Mockito. A test reads from top to bottom: the reader sees the data, the stubs, the call and the checks in one method.

## Steps

### 1. Locate the class and the existing test

The argument is optional: a class name (`Calculator`) or a file path. If it is absent, infer the class from context or ask.

- Find `src/main/java/**/<ClassName>.java`. Read it.
- Find `src/test/java/**/<ClassName>Test.java`. If it exists, read it.

### 2. Detect libraries

Query the build tool (`pom.xml` → Maven, `build.gradle*` → Gradle):

```bash
# Maven
mvn dependency:list 2>/dev/null | grep -iE "junit|assertj|mockito"
# Gradle
./gradlew dependencies --configuration testRuntimeClasspath -q 2>/dev/null | grep -iE "junit|assertj|mockito"
```

Assume JUnit 5 + AssertJ + Mockito. If the project uses JUnit 4, tell the user and use plain JUnit 4 asserts. If a library is missing, suggest the dependency for the build file.

### 3. Analyze the class

| Item | What to collect |
|---|---|
| Public methods | Parameters and return type |
| Types | Classify every constructor dependency, parameter type and return type: **collaborator** (mock) or **data** (real instance, see [Data classes](#data-classes)) |
| Code paths | Each branch (`if`/`switch`), each thrown exception (also from the constructor), each null check, the happy path. Count branches, not input values. |
| Assertion targets | Return value, state change, thrown exception, or a call on a collaborator (void methods) |

Map code paths to test groups: inputs that hit the **same branch** go into one `@ParameterizedTest`; **different branches** get separate test methods. One guard clause gives exactly two test groups.

### 4. Write the test class

Follow the [canonical example](#canonical-example) and the [rules](#rules). Edit the existing `<ClassName>Test.java`, or write `src/test/java/<package>/<ClassName>Test.java`.

### 5. Self-check

Search the test for every pattern in the **BAD** columns of the rules. Fix each hit. Check the imports. Check that every planned test group exists.

### 6. Run the test

Run only the new or changed test class:

```bash
# Maven
mvn -q test -Dtest=<ClassName>Test > /tmp/junit-run.log 2>&1; tail -60 /tmp/junit-run.log
# Gradle
./gradlew test --tests '*.<ClassName>Test' > /tmp/junit-run.log 2>&1; tail -60 /tmp/junit-run.log
```

- Fix compile errors and test errors, then run again. Stop after 3 runs and report what still fails.
- If a test fails because the production code looks wrong, do not change the expected value to match the code. Keep the test and report the suspected bug to the user.
- Do not delete a test, add `@Disabled`, or weaken an assertion to get a green run.

## Canonical example

```java
package com.example;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.math.BigDecimal;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.InstanceOfAssertFactories.list;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class OrderServiceTest {

    @Mock
    PaymentGateway paymentGateway;

    @Mock
    CustomerRepository customerRepository;

    OrderService subject;

    @BeforeEach
    void setUp() {
        subject = new OrderService(paymentGateway, customerRepository);
    }

    @Test
    @DisplayName("Accepted payment creates an order for the customer address")
    void whenPaymentAccepted_thenOrderIsAccepted() {
        // Arrange
        var customerId = "c-1";
        var amount = new BigDecimal("100.00");
        var city = "Berlin";
        var skus = List.of("A-1", "B-2");
        var request = new OrderRequest(customerId, amount, skus, OrderChannel.WEB);
        var customer = new Customer(customerId, "Alice", new Address("Main St 1", city, "10115"));
        when(customerRepository.findById(customerId)).thenReturn(customer);
        when(paymentGateway.charge(customerId, amount)).thenReturn(true);

        // Act
        var order = subject.createOrder(request);

        // Assert
        assertThat(order)
            .returns(OrderStatus.ACCEPTED, Order::status)
            .returns(amount, Order::amount)
            .returns(city, o -> o.shippingAddress().city())
            .extracting(Order::items, list(OrderItem.class))
            .extracting(OrderItem::sku)
            .containsExactlyElementsOf(skus);
    }

    @Test
    @DisplayName("Declined payment throws PaymentFailedException")
    void whenPaymentDeclined_thenThrowPaymentFailedException() {
        // Arrange
        var customerId = "c-1";
        var amount = new BigDecimal("100.00");
        var request = new OrderRequest(customerId, amount, List.of("A-1"), OrderChannel.WEB);
        var customer = new Customer(customerId, "Alice", new Address("Main St 1", "Berlin", "10115"));
        when(customerRepository.findById(customerId)).thenReturn(customer);
        when(paymentGateway.charge(customerId, amount)).thenReturn(false);

        // Act & Assert
        assertThatThrownBy(() -> subject.createOrder(request))
            .isInstanceOf(PaymentFailedException.class)
            .hasMessage("Payment declined");
    }

    @ParameterizedTest
    @ValueSource(strings = { "0.00", "-1.00" })
    @DisplayName("Amount that is not positive is rejected before payment")
    void whenAmountNotPositive_thenThrowIllegalArgumentException(BigDecimal amount) {
        // Arrange
        var request = new OrderRequest("c-1", amount, List.of("A-1"), OrderChannel.WEB);

        // Act & Assert
        assertThatThrownBy(() -> subject.createOrder(request))
            .isInstanceOf(IllegalArgumentException.class)
            .hasMessage("Amount must be positive");
    }
}
```

The first two tests repeat their Arrange lines on purpose: each test reads alone. The data objects are built inline with their constructors; a helper would only hide one line.

## Rules

### Readability

- The stubs, the call on `subject` and the assertions are in the test method. Duplication between tests is correct when it makes each test easier to read.
- Build data objects inline with their constructor or existing builder (record constructor, Lombok `@Builder`).
- The only permitted helper builds a data object when that takes several statements (for example a POJO with setters only, or a deep object graph) and two or more tests need it. It is a `private static a<Type>(...)` / `an<Type>(...)` method at the bottom of the test class. Its parameters are the values that the tests change; all other fields get fixed defaults.
- `@BeforeEach` only creates `subject`.
- Create data objects in each test. The only shared fields are the mocks and `subject`. Shared mutable data makes the result depend on test order.

Why: a reader must see every value that drives the result without leaving the test method.

| BAD | GOOD |
|---|---|
| A helper that calls `subject`, `when`, `verify`, `assertThat` or uses an `ArgumentCaptor`; a custom assert helper such as `assertOrderValid(order)` | Inline the code into each test |
| `when(...)` in `@BeforeEach` | Stub in each test that needs it |
| A helper that wraps one constructor or builder call: `anOrderRequest(id, amount)` returning `new OrderRequest(id, amount, WEB)` | Call the constructor inline: `new OrderRequest(id, amount, WEB)` |
| A Mother, Fixtures or builder class that you created | Inline construction; a data helper only under the rule above |
| A computed expected value or stub answer (`thenReturn(amount > 0)`, `price * 2`) | A literal or an Arrange variable |

### Data classes

A data class carries data and has no external dependencies: a `record`; a Lombok `@Data` / `@Value` / `@Builder` / `@Getter`+`@Setter` class; a POJO with only fields, getters and setters; a generated class (OpenAPI model, protobuf message, jOOQ record); a JPA `@Entity`; a value or domain object without collaborators (`Money`, `Order` with `total()` or `isActive()`).

Why: a mocked data object returns `null` for every field that is not stubbed, hides invalid states, and breaks when a field is renamed. A real instance is shorter and shows the data.

Mock only collaborators: repositories, HTTP clients, message producers, file system access, other services. Use real instances for time and randomness: `Clock.fixed(...)`, `new Random(seed)`.

| BAD | GOOD |
|---|---|
| `mock(Dto.class)`, `@Mock Dto`, `spy(dto)`, `when(dto.getX())`, `RETURNS_DEEP_STUBS` | A real instance: constructor, existing builder, or a data helper under the readability rule |
| A collaborator stub returns a mocked data object | `when(repository.findById(id)).thenReturn(new Customer(id, "Alice", address))` |
| `@Mock Clock`, `when(clock.instant())` | `Clock.fixed(Instant.parse("2026-01-01T00:00:00Z"), ZoneOffset.UTC)` passed to the constructor |

### Assertions

Use one `assertThat` chain per Act result. It starts at the root object. Why: one chain shows all checks of one object in one place, and the failure message names the root object.

Order of the chain:

1. `.returns(expected, Type::field)` for each scalar field, `.returns(expected, o -> o.nested().field())` for a nested field.
2. `.returns(List.of(...), Type::items)` for a collection that the chain does not extract.
3. `.extracting(...)` at the end. It changes the object under test, so all `.returns(...)` on the root come before it. Further `.extracting(...)` calls can follow, for example `.extracting(Order::items, list(OrderItem.class)).extracting(OrderItem::sku).containsExactly(...)`.

| BAD | GOOD |
|---|---|
| `assertThat(order.getStatus()).isEqualTo(ACCEPTED);`<br>`assertThat(order.getItems()).hasSize(2);` | `assertThat(order).returns(ACCEPTED, Order::getStatus).extracting(Order::getItems, list(OrderItem.class)).hasSize(2);` |
| Two `assertThat` calls on the same Act result | One chain |
| `.satisfies(...)` | `.returns(...)` or a final `.extracting(...)` |
| `isInstanceOf(Foo.class)` followed by a cast: `.isInstanceOf(Foo.class)` and then `assertThat((Foo) result)`, `Foo.class.cast(result)` or `.extracting(r -> ((Foo) r).field())`; `if (result instanceof Foo foo)` | `assertThat(result).asInstanceOf(type(Foo.class)).returns(x, Foo::field)`. `isInstanceOf(...)` without a cast is correct, also in `assertThatThrownBy(...).isInstanceOf(X.class)`. |
| Raw factory constants `as(LIST)`, `as(MAP)`; field-name strings `extracting("sku")` | Typed factories `list(Foo.class)`, `map(K.class, V.class)`, `type(Foo.class)`; method references |

Other forms:

| Case | Form |
|---|---|
| One value | `assertThat(result).isEqualTo(expected)` |
| Exception | `assertThatThrownBy(() -> subject.call(input)).isInstanceOf(X.class).hasMessage("…")` |
| Argument passed to a non-void collaborator | Stub with the exact arguments; strict stubs fail on a mismatch |
| Argument passed to a void collaborator | `verify(producer).send(captor.capture());` then one chain on `captor.getValue()` |
| Two different root objects (the result and a captured argument) | `SoftAssertions.assertSoftly(s -> { s.assertThat(order).returns(…); s.assertThat(captor.getValue()).returns(…); })`, one chain per root |

### Mocking and class structure

- One `<ClassName>Test` per class under test. If the class has collaborators, declare mocks with `@Mock` and add `@ExtendWith(MockitoExtension.class)`. Without collaborators, do not add the extension.
- Do not use `@InjectMocks`. Create `subject` with its constructor in `@BeforeEach setUp()`, so a constructor change breaks the compile. Why: `@InjectMocks` silently skips a new dependency, and the test then fails with a `NullPointerException`. For a class with only static methods, call the class directly; no `subject` field.
- Do not use `mockStatic` or `mockConstruction`. Test the class with the real static call or the real `new`; assert the results that are deterministic.
- Do not `verify()` a stubbed method: strict stubs already fail on an unused stub. Use `verify()` only for a void method when the call is the expected outcome.
- Name test methods `when<Condition>_then<Expectation>`. Put `@DisplayName` on every test method.
- Use `@Nested` only when the class has 5 or more public methods: one `@Nested` class per method. A method with one test keeps it at top level, without a `@Nested` class. `@DisplayName` is optional on a `@Nested` class with a clear name.
- Test fields (instance and static) and parameterized-test parameters have no access modifier and no `final`. This is an exception to the Java style rule.

### AAA, parameters and coverage

- Sections `// Arrange`, `// Act`, `// Assert` with a blank line between them; `// Act & Assert` for `assertThatThrownBy`.
- In a non-parameterized test, assign each input value to a `var` named after its role. Use the variable in the stub, in the call and in the assertion. Do not repeat a literal in one test.
- One test checks one expected outcome. Test behaviour, not implementation. Cover each code path exactly once.
- Inputs that hit the same branch (null, empty, zero, negative) are rows of one `@ParameterizedTest` (`@CsvSource`, `@ValueSource`, `@EnumSource`, `@MethodSource`). Signal: two method names that differ only by the input (`whenNull_thenThrow`, `whenEmpty_thenThrow`).
- No `if`, loops or `switch` in test code.

## Edge cases

| Case | Action |
|---|---|
| No public methods | Suggest an integration test, or test through the public caller |
| Kotlin | Use Kotlin syntax; keep the same rules |
| Existing tests that break these rules | Refactor them: inline helpers that stub, call `subject` or assert; merge per-field `assertThat` calls into one chain; replace mocked data classes with real instances. Explain each change. |
