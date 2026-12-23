# --- Build stage: SDK, app and migration bundle ------------------------------
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build

RUN dotnet tool install --global dotnet-ef --version 10.0.16
ENV PATH="$PATH:/root/.dotnet/tools"

WORKDIR /workspace
COPY ZoneAPI/ZoneAPI.csproj ZoneAPI/
RUN dotnet restore ZoneAPI/ZoneAPI.csproj

COPY . .
WORKDIR /workspace/ZoneAPI
RUN dotnet publish -c Release -o /out /p:UseAppHost=false

# Self-contained migration bundle, run by the Kubernetes init container
RUN mkdir -p /app \
    && dotnet ef migrations bundle \
    --configuration Release \
    --output /app/efbundle \
    --self-contained --target-runtime linux-x64 \
    && chmod 755 /app/efbundle

# --- Runtime stage: no SDK or source code ------------------------------------
FROM mcr.microsoft.com/dotnet/aspnet:10.0

# curl is used by the Compose health check and the pipeline's health test
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/*

RUN useradd --no-create-home --shell /usr/sbin/nologin --uid 10001 appuser

COPY --from=build /out /out
COPY --from=build /app/efbundle /app/efbundle

WORKDIR /out
USER 10001

EXPOSE 8080
ENTRYPOINT ["dotnet", "ZoneAPI.dll"]
