# gitops/hirescope/

Plain manifests that ArgoCD applies next to the Hirescope chart. Today that is only
`sealedsecret.yaml`, the encrypted `hirescope-secrets` Secret, made by:

```bash
./scripts/seal-hirescope-secrets.sh          # needs a running cluster with the sealed-secrets app synced
```

The file is safe to commit: only the controller in this cluster can decrypt it. Recreating the cluster
creates a new controller key, so run the script again after `make down && make up`.
