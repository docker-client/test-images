//go:build tools

// Package tools makes the upstream registry a direct dependency,
// so that Dependabot proposes updates for it.
package tools

import _ "github.com/distribution/distribution/v3/cmd/registry"
