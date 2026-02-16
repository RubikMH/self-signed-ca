# Contributing to Self-Signed CA Toolkit

Thank you for your interest in contributing! This document provides guidelines and instructions for contributing to this project.

## How to Contribute

### Reporting Bugs

If you find a bug, please open an issue with:
- Clear description of the problem
- Steps to reproduce
- Expected vs actual behavior
- Your environment (OS, OpenSSL version, etc.)
- Any relevant logs or error messages

### Suggesting Enhancements

Enhancement suggestions are welcome! Please open an issue with:
- Clear description of the enhancement
- Use case / why it would be useful
- Proposed implementation (if you have ideas)

### Pull Requests

1. **Fork the repository**
   ```bash
   git clone https://github.com/RubikMH/self-signed-ca.git
   cd self-signed-ca
   ```

2. **Create a feature branch**
   ```bash
   git checkout -b feature/your-feature-name
   ```

3. **Make your changes**
   - Follow the existing code style
   - Add tests if applicable
   - Update documentation
   - Test your changes

4. **Commit your changes**
   ```bash
   git add .
   git commit -m "Description of your changes"
   ```

5. **Push to your fork**
   ```bash
   git push origin feature/your-feature-name
   ```

6. **Create a Pull Request**
   - Provide clear description of changes
   - Link any related issues
   - Ensure all tests pass

## Development Guidelines

### Code Style

**Bash Scripts:**
- Use `#!/bin/bash` shebang
- Enable error handling: `set -e`
- Use meaningful variable names
- Add comments for complex logic
- Use functions for reusable code
- Follow existing indentation (2 spaces)

**Documentation:**
- Use clear, concise language
- Include examples where helpful
- Keep README.md updated
- Add comments in scripts

### Testing

Before submitting a PR:

```bash
# Test setup script
./scripts/setup-ca.sh

# Test certificate generation
./scripts/sign-certificate.sh test.example.com

# Test certificate viewing
./scripts/view-certificate.sh ~/my-ca/certs/test.example.com-cert.pem

# Cleanup test CA
rm -rf ~/my-ca
```

### Documentation

- Update README.md for new features
- Add examples in `examples/` directory
- Update troubleshooting guide for common issues
- Keep documentation in sync with code

## Project Structure

```
self-signed-ca/
├── scripts/              # Main scripts
│   ├── setup-ca.sh      # CA initialization
│   ├── sign-certificate.sh
│   ├── revoke-certificate.sh
│   └── view-certificate.sh
├── examples/            # Usage examples
│   ├── kubernetes/      # K8s integration
│   └── docker/          # Docker integration
├── docs/                # Additional documentation
│   ├── troubleshooting.md
│   └── certificate-management.md
├── README.md            # Main documentation
├── LICENSE              # MIT License
└── CONTRIBUTING.md      # This file
```

## Adding New Features

### New Script

If adding a new script:

1. Place in `scripts/` directory
2. Make executable: `chmod +x scripts/your-script.sh`
3. Follow existing script template
4. Add usage documentation
5. Update main README.md

### New Example

If adding a new example:

1. Place in appropriate `examples/` subdirectory
2. Include README.md with explanation
3. Provide complete, working examples
4. Test thoroughly

### Documentation Updates

- Keep language clear and beginner-friendly
- Include practical examples
- Link related documentation
- Update table of contents if needed

## Commit Message Guidelines

Use clear, descriptive commit messages:

```
Add support for ECDSA certificates

- Implement ECDSA key generation
- Update sign-certificate.sh to support algorithm selection
- Add examples and documentation
- Add tests for ECDSA certificates

Fixes #123
```

Format:
- First line: Brief summary (50 chars max)
- Blank line
- Detailed description
- Link issues/PRs

## Code of Conduct

### Our Standards

- Be respectful and inclusive
- Welcome newcomers
- Accept constructive criticism
- Focus on what's best for the community
- Show empathy towards others

### Unacceptable Behavior

- Harassment or discriminatory language
- Personal attacks
- Publishing private information
- Trolling or insulting comments

## Questions?

- Open an issue for questions
- Check existing issues/PRs
- Review documentation first

## License

By contributing, you agree that your contributions will be licensed under the MIT License.

## Recognition

Contributors will be recognized in the project README.md.

---

Thank you for contributing to make this project better! 🎉
