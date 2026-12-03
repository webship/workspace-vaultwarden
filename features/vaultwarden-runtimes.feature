Feature: A Vaultwarden project on Docker Compose, Podman and Kubernetes
  The builder builds on DDEV by default, and with --runtime on Docker Compose, Podman or a Kubernetes cluster. A project
  built there has the row a DDEV project has: its state and the runtime's menu. The server serves its own TLS there
  (the web vault needs HTTPS), so its address is https://, which the row's http:// link does not show yet.

  # Each scenario drives a real project of that runtime, built with cmd-vaultwarden-project.sh --runtime: the first running
  # one the workspace holds. Without one it is skipped, with the reason. In the plugin's CI the Docker Compose project is
  # the one the manifest's featuresSite builds: ci-vaultwarden.

  @needs-runtime-docker @needs-platform-vaultwarden
  Scenario: A Vaultwarden project built on Docker Compose runs, with the DOCKER menu
    Given I am on the folder of the "docker" site
     Then the row of the "docker" site should show "Running"
      And the row of the "docker" site should carry the "DOCKER" menu and no DDEV menu

  @needs-runtime-podman @needs-platform-vaultwarden
  Scenario: A Vaultwarden project built on Podman runs, with the PODMAN menu
    Given I am on the folder of the "podman" site
     Then the row of the "podman" site should show "Running"
      And the row of the "podman" site should carry the "PODMAN" menu and no DDEV menu

  @needs-runtime-kubernetes @needs-platform-vaultwarden
  Scenario: A Vaultwarden project built on Kubernetes runs, with the K8S menu
    Given I am on the folder of the "kubernetes" site
     Then the row of the "kubernetes" site should show "Running"
      And the row of the "kubernetes" site should carry the "K8S" menu and no DDEV menu
