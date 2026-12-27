FROM dart:3.12.2 AS build

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./
RUN dart pub get --enforce-lockfile

COPY bin bin
COPY lib lib
RUN dart compile exe bin/main.dart -o bot

FROM scratch

COPY --from=build /runtime/ /
COPY --from=build /app/bot /app/bot

WORKDIR /app
ENV DART_ENV=production
USER 65532:65532

ENTRYPOINT ["/app/bot"]
