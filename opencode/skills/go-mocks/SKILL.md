---
name: go-mocks
description: >
  Generate mocks for Go interfaces using mockgen. Triggers: adding new
  interfaces, refactoring interfaces, updating mocks, go:generate directives,
  gomock, mockgen commands, or mock usage in tests.
license: MIT
compatibility: opencode
---

# Go: Mocks

Mocks come from `go.uber.org/mock`. Follow the layout the repo already has.
For a new package:

```go
// interfaces.go, in the package that uses the interfaces
//go:generate go tool mockgen -source=interfaces.go -destination=mock_interfaces_test.go -package=orders_test
```

- The mock sits next to the interface, in a `_test.go` file with
  `package <name>_test`.
- Go can't import `_test.go` files from another package, so never put them in a
  shared `mocks/` directory. If several packages really need the same mock,
  generate a normal file (`mock/orders_mock.go`, `package mock`).
- `go tool mockgen` needs the tool in `go.mod`
  (`go get -tool go.uber.org/mock/mockgen`). That's a new dependency if the repo
  doesn't have it: ask first.
- After changing a mocked interface, run `make mocks`, or `go generate ./...`
  without that target. Some directives sit behind the `integration` tag:
  `go generate -tags=integration ./...`.
- If that also rewrites mocks you didn't touch, they were already stale: leave
  them out of your change and mention it.
- Never edit a generated mock, and don't hand-write fakes. Commit the generated files.

## Using them

- One controller per test and subtest: `gomock.NewController(t)`, owned by the fixture.
- Match exact arguments when they are what the test proves, `gomock.Any()` otherwise.
- Assert that something isn't called with `.Times(0)`.
