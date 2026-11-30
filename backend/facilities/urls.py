from rest_framework.routers import DefaultRouter

from .views import BuildingViewSet, MaintenanceCategoryViewSet, RoomViewSet

router = DefaultRouter()
router.register("buildings", BuildingViewSet, basename="building")
router.register("rooms", RoomViewSet, basename="room")
router.register("categories", MaintenanceCategoryViewSet, basename="category")

urlpatterns = router.urls
