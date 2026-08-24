# Repository Configuration Guide — GitHub Pages & Actions Setup

This guide documents the mandatory GitHub repository settings required for automated GitHub Pages deployment and live Selenium test execution.

---

## 1. Enabling GitHub Pages for GitHub Actions

1. Go to your GitHub repository on [GitHub.com](https://github.com).
2. Click on **Settings** > **Pages**.
3. Under **Build and deployment**:
   - **Source**: Select **GitHub Actions**.

---

## 2. GitHub Actions Workflow Permissions

Ensure your repository permits workflows to write Pages and deployment tokens.

1. Go to **Settings** > **Actions** > **General**.
2. Scroll to **Workflow permissions**:
   - Select **Read and write permissions**.
   - Check **Allow GitHub Actions to create and approve pull requests**.
3. Click **Save**.

The `.github/workflows/deploy-and-test.yml` file explicitly specifies these required token permissions:
```yaml
permissions:
  contents: write
  pages: write
  id-token: write
```

---

## 3. Environment Variables & Secrets (Optional Overrides)

If your live deployment URL differs from default `https://<username>.github.io/<repository-name>/`:

1. Go to **Settings** > **Secrets and variables** > **Actions**.
2. Click **New repository variable**.
   - Name: `BASE_URL`
   - Value: `https://your-custom-domain.com` or `https://username.github.io/project`
